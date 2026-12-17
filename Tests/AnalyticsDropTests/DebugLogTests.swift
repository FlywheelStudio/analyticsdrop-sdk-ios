import XCTest
@testable import AnalyticsDrop

/// Debug payload logging (backend D68, FlywheelStudio/analyticsdrop#78): with `debug: true` the SDK
/// logs each event's JSON, each batch's HTTP status and the backend's per-batch report.
final class DebugLogTests: XCTestCase {
    private var lines: [String] = []
    private let linesLock = NSLock()

    override func setUp() {
        super.setUp()
        lines = []
        DebugLog.sink = { [weak self] line in
            guard let self else { return }
            self.linesLock.lock(); self.lines.append(line); self.linesLock.unlock()
        }
    }

    override func tearDown() {
        DebugLog.sink = nil
        StubProtocol.body = Data()
        super.tearDown()
    }

    private var captured: [String] { linesLock.lock(); defer { linesLock.unlock() }; return lines }

    private static let report: [String: Any] = [
        "received": 1, "accepted": 1, "duplicates": 0, "skipped": 0,
        "truncated": 1, "truncatedFields": ["event.properties.note"],
        "droppedProperties": 0, "droppedFields": [String](),
        "reservedKeyConflicts": 0, "reservedKeys": [String](), "thumbnailsDropped": 0,
    ]

    private func event(thumbnail: String? = nil) -> WireEvent {
        WireEvent(
            type: "screen_view", eventId: "e", anonymousId: "a", userId: nil, sessionId: "s",
            seq: 1, ts: "2026-12-16T00:00:00Z",
            screen: WireScreen(fingerprint: "Home", kind: "uikit", thumbnailPng: thumbnail, name: nil),
            event: nil,
            context: WireContext(appVersion: "1", build: "1", os: "iOS", device: "d", sdk: SDKInfo.version),
            userProperties: ["plan": .string("pro")]
        )
    }

    // MARK: - Pure helpers

    func testEventJSONCarriesUserPropertiesAndContext() throws {
        let json = try XCTUnwrap(DebugLog.eventJSON(event()))
        let obj = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        XCTAssertEqual((obj["userProperties"] as? [String: Any])?["plan"] as? String, "pro")
        XCTAssertEqual((obj["context"] as? [String: Any])?["os"] as? String, "iOS")
    }

    func testEventJSONNeverCarriesAThumbnail() throws {
        let ev = event(thumbnail: "iVBORSECRET")
        let json = try XCTUnwrap(DebugLog.eventJSON(ev))
        XCTAssertFalse(json.contains("thumbnailPng"))
        XCTAssertFalse(json.contains("SECRET"))
        XCTAssertEqual(ev.screen?.thumbnailPng, "iVBORSECRET", "the event itself is untouched")
    }

    func testIngestLineReportsReportSkippedAndReasons() throws {
        let body = try JSONSerialization.data(withJSONObject: [
            "accepted": 1, "deduped": 0, "skipped": 1, "reasons": ["ts: bad"], "report": Self.report,
        ])
        let line = try XCTUnwrap(DebugLog.ingestLine(body))
        XCTAssertTrue(line.hasPrefix("ingest "))
        let obj = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(line.dropFirst("ingest ".count).utf8)) as? [String: Any])
        XCTAssertEqual(obj["skipped"] as? Int, 1)
        XCTAssertEqual(obj["reasons"] as? [String], ["ts: bad"])
        XCTAssertEqual((obj["report"] as? [String: Any])?["truncated"] as? Int, 1)
    }

    func testIngestLineIsNilForAnOldBackendOrNonJSON() {
        XCTAssertNil(DebugLog.ingestLine(Data(#"{"accepted":1,"deduped":0}"#.utf8)))
        XCTAssertNil(DebugLog.ingestLine(Data("not json".utf8)))
        XCTAssertNil(DebugLog.ingestLine(nil))
    }

    // MARK: - Upload

    private func upload(debug: Bool, body: Data) -> UploadResult {
        StubProtocol.body = body
        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [StubProtocol.self]
        let client = APIClient(
            config: AnalyticsDropConfig(apiKey: "k", endpoint: URL(string: "https://stub.test")!, debug: debug),
            session: URLSession(configuration: cfg))
        let done = expectation(description: "upload")
        var result: UploadResult?
        client.uploadLines([Data(#"{"type":"track"}"#.utf8)]) { result = $0; done.fulfill() }
        wait(for: [done], timeout: 5)
        return result ?? .retriable
    }

    func testDebugOnLogsStatusAndReport() throws {
        let body = try JSONSerialization.data(withJSONObject: ["accepted": 1, "deduped": 0, "report": Self.report])
        XCTAssertEqual(upload(debug: true, body: body), .success)
        XCTAssertTrue(captured.contains { $0.contains("(HTTP 200)") }, "\(captured)")
        let ingest = try XCTUnwrap(captured.first { $0.hasPrefix("[AnalyticsDrop] ingest ") })
        XCTAssertTrue(ingest.contains("\"truncatedFields\":[\"event.properties.note\"]"), ingest)
    }

    func testDebugOffLogsNothing() throws {
        let body = try JSONSerialization.data(withJSONObject: ["accepted": 1, "deduped": 0, "report": Self.report])
        XCTAssertEqual(upload(debug: false, body: body), .success)
        XCTAssertFalse(captured.contains { $0.contains("(HTTP 200)") || $0.contains("] ingest ") }, "\(captured)")
    }

    func testAnUnreadableBodyStillSucceeds() {
        XCTAssertEqual(upload(debug: true, body: Data("not json".utf8)), .success)
        XCTAssertFalse(captured.contains { $0.contains("] ingest ") })
    }

    // MARK: - Emit

    func testDebugCoreLogsEachEventsJSONAtEmit() throws {
        let service = "dev.analyticsdrop.sdk.test-\(UUID().uuidString)"
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("addebug-\(UUID().uuidString)", isDirectory: true)
        let suite = "adtest-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer {
            IdentityManager.deletePersistedId(service: service)
            try? FileManager.default.removeItem(at: dir)
            UserDefaults().removePersistentDomain(forName: suite)
        }
        let core = Core(optOut: OptOutStore(defaults: defaults), identityService: service,
                        queueDirectory: dir, userPropertiesStore: UserPropertiesStore(defaults: defaults))
        var config = AnalyticsDropConfig(apiKey: "k", endpoint: URL(string: "http://127.0.0.1:9")!, debug: true)
        config.flushThreshold = 1000
        config.flushInterval = 1000
        core.start(config: config)
        core.setUserProperties(["plan": "pro"])
        core.track("checkout", properties: ["amount": 9])
        core.syncForTesting { }

        let line = try XCTUnwrap(captured.first { $0.hasPrefix("[AnalyticsDrop] event ") && $0.contains("checkout") })
        let json = Data(line.dropFirst("[AnalyticsDrop] event ".count).utf8)
        let obj = try XCTUnwrap(try JSONSerialization.jsonObject(with: json) as? [String: Any])
        XCTAssertEqual((obj["event"] as? [String: Any])?["properties"] as? [String: Int], ["amount": 9])
        XCTAssertEqual((obj["userProperties"] as? [String: Any])?["plan"] as? String, "pro")
    }
}

/// Answers every request with HTTP 200 and `StubProtocol.body`.
final class StubProtocol: URLProtocol {
    static var body = Data()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
