import XCTest
@testable import AnalyticsDrop

/// `setInternal` and the build environment (backend D60): the flag is absent until set, persists
/// across launches, survives `reset()`, never stops events; the environment rides on every event.
final class InternalFlagTests: XCTestCase {
    private var service: String!
    private var dir: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var flagStore: InternalFlagStore!

    override func setUpWithError() throws {
        try super.setUpWithError()
        service = "dev.analyticsdrop.sdk.test-\(UUID().uuidString)"
        dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("adinternal-\(UUID().uuidString)", isDirectory: true)
        suiteName = "adtest-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        flagStore = InternalFlagStore(defaults: defaults)
    }

    override func tearDownWithError() throws {
        IdentityManager.deletePersistedId(service: service)
        try? FileManager.default.removeItem(at: dir)
        UserDefaults().removePersistentDomain(forName: suiteName)
        try super.tearDownWithError()
    }

    private func makeCore() -> Core {
        Core(optOut: OptOutStore(defaults: defaults), identityService: service, queueDirectory: dir,
             userPropertiesStore: UserPropertiesStore(defaults: defaults), internalFlagStore: flagStore)
    }

    private func start(_ core: Core, environment: AnalyticsDropEnvironment? = .production) {
        var config = AnalyticsDropConfig(apiKey: "ad_test", endpoint: URL(string: "http://127.0.0.1:9")!, debug: false)
        config.environment = environment
        core.start(config: config)
    }

    private func lastContext(_ core: Core) throws -> [String: Any] {
        let event = try XCTUnwrap(core.drainQueuedEventsForTesting().last { $0["type"] as? String == "track" })
        return try XCTUnwrap(event["context"] as? [String: Any])
    }

    func testTheFlagIsAbsentUntilSet() throws {
        let core = makeCore()
        start(core)
        core.track("t", properties: nil)
        XCTAssertFalse(try lastContext(core).keys.contains("internal"))
    }

    func testTheFlagRidesOnEventsAndSurvivesARelaunch() throws {
        let first = makeCore()
        start(first)
        first.setInternal(true)
        first.track("t", properties: nil)
        XCTAssertEqual(try lastContext(first)["internal"] as? Bool, true)

        let relaunched = makeCore()
        start(relaunched)
        relaunched.track("t", properties: nil)
        XCTAssertEqual(try lastContext(relaunched)["internal"] as? Bool, true)
    }

    func testResetDoesNotClearTheFlag() throws {
        let core = makeCore()
        start(core)
        core.setInternal(true)
        core.reset()
        core.track("after", properties: nil)
        XCTAssertEqual(try lastContext(core)["internal"] as? Bool, true)
        XCTAssertEqual(flagStore.value, true)
    }

    func testFalseUnmarksAndASetBeforeStartIsKept() throws {
        flagStore.value = true
        let core = makeCore()
        core.setInternal(false)
        start(core)
        core.track("t", properties: nil)
        XCTAssertEqual(try lastContext(core)["internal"] as? Bool, false)
        XCTAssertEqual(flagStore.value, false)
    }

    func testAnInternalDeviceStillSendsEvents() throws {
        let core = makeCore()
        core.setInternal(true)
        start(core)
        core.track("t", properties: nil)
        XCTAssertNoThrow(try lastContext(core))
    }

    func testTheEnvironmentRidesOnEveryEvent() throws {
        let core = makeCore()
        start(core, environment: .testflight)
        core.track("t", properties: nil)
        XCTAssertEqual(try lastContext(core)["environment"] as? String, "testflight")
    }

    func testDetection() {
        let d = AnalyticsDropEnvironment.detect
        XCTAssertEqual(d(true, false, false, "receipt"), .debug)
        XCTAssertEqual(d(false, true, false, "receipt"), .debug)
        XCTAssertEqual(d(false, false, true, "receipt"), .debug)
        XCTAssertEqual(d(false, false, false, "sandboxReceipt"), .testflight)
        XCTAssertEqual(d(false, false, false, "receipt"), .production)
        XCTAssertEqual(d(false, false, false, nil), .production)
        // This test process runs under XCTest, so the default detection says debug.
        XCTAssertEqual(AnalyticsDropEnvironment.detect(), .debug)
    }
}
