import XCTest
@testable import AnalyticsDrop

/// Test mode sends nothing and writes nothing (decision 008).
final class TestModeIsolationTests: XCTestCase {
    override func tearDown() {
        Core.setSharedForSDKTests(nil)
        super.tearDown()
    }

    private func defaultsSnapshot() -> [String: String] {
        let keys = [OptOutStore.defaultsKey, UserPropertiesStore.defaultsKey, InternalFlagStore.defaultsKey]
        var out: [String: String] = [:]
        for key in keys { out[key] = String(describing: UserDefaults.standard.object(forKey: key)) }
        return out
    }

    private func queueDirectoryListing() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: EventQueue.defaultDirectory().path))?.sorted() ?? []
    }

    func testTestModeCreatesNoTransportAndWritesNoKeychainDefaultsOrFiles() {
        let clientsBefore = APIClient.createdCount
        let idBefore = IdentityManager.persistedId()
        let defaultsBefore = defaultsSnapshot()
        let filesBefore = queueDirectoryListing()

        AnalyticsDrop.startForTesting()
        AnalyticsDrop.start(apiKey: "k", endpoint: URL(string: "http://127.0.0.1:9")!)
        AnalyticsDrop.identify("u")
        AnalyticsDrop.setUserProperties(["plan": "pro"])
        AnalyticsDrop.setInternal(true)
        AnalyticsDrop.setEnabled(false)
        AnalyticsDrop.setEnabled(true)
        for i in 0..<50 { AnalyticsDrop.track("e\(i)") } // past the flush threshold
        AnalyticsDrop.reset()
        AnalyticsDrop.track("last")
        AnalyticsDrop.resetForTesting()
        _ = AnalyticsDrop.capturedEvents // waits for the calls above

        XCTAssertEqual(APIClient.createdCount, clientsBefore, "test mode created a transport")
        XCTAssertEqual(IdentityManager.persistedId(), idBefore, "test mode wrote the Keychain")
        XCTAssertEqual(defaultsSnapshot(), defaultsBefore, "test mode wrote UserDefaults")
        XCTAssertEqual(queueDirectoryListing(), filesBefore, "test mode wrote the queue directory")
    }

    func testTheTransportCountCanFail() throws {
        let before = APIClient.createdCount
        _ = APIClient(config: AnalyticsDropConfig(apiKey: "k", endpoint: URL(string: "http://127.0.0.1:9")!, debug: false))
        XCTAssertEqual(APIClient.createdCount, before + 1)
    }

    /// `start()` ran first (a test host app's launch), then the test calls `startForTesting()`.
    func testStartForTestingStopsALiveCore() throws {
        let service = "dev.analyticsdrop.sdk.test-\(UUID().uuidString)"
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("adtestmode-\(UUID().uuidString)", isDirectory: true)
        let suite = "adtest-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer {
            IdentityManager.deletePersistedId(service: service)
            try? FileManager.default.removeItem(at: dir)
            UserDefaults().removePersistentDomain(forName: suite)
        }
        let live = Core(optOut: OptOutStore(defaults: defaults), identityService: service, queueDirectory: dir,
                        userPropertiesStore: UserPropertiesStore(defaults: defaults),
                        internalFlagStore: InternalFlagStore(defaults: defaults))
        Core.setSharedForSDKTests(live)
        AnalyticsDrop.start(apiKey: "k", endpoint: URL(string: "http://127.0.0.1:9")!)
        AnalyticsDrop.track("live")
        XCTAssertNotNil(live.anonymousIdForTesting, "the live core did not start")

        AnalyticsDrop.startForTesting()
        AnalyticsDrop.setUserProperties(["plan": "pro"])
        AnalyticsDrop.track("captured")

        XCTAssertEqual(AnalyticsDrop.capturedEvents.map(\.name), [nil, "captured"])
        XCTAssertNil(live.anonymousIdForTesting, "the live core still has an identity")
        XCTAssertTrue(live.drainQueuedEventsForTesting().isEmpty, "the live core still buffers")
        XCTAssertNil(defaults.object(forKey: UserPropertiesStore.defaultsKey), "test mode wrote the live store")
    }
}
