import XCTest
@testable import AnalyticsDrop

/// `setUserProperties` — custom user traits sent as `userProperties` on every event.
final class UserPropertiesTests: XCTestCase {
    private var service: String!
    private var dir: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var optOut: OptOutStore!
    private var store: UserPropertiesStore!

    override func setUpWithError() throws {
        try super.setUpWithError()
        service = "dev.analyticsdrop.sdk.test-\(UUID().uuidString)"
        dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("adprops-\(UUID().uuidString)", isDirectory: true)
        suiteName = "adtest-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        optOut = OptOutStore(defaults: defaults)
        store = UserPropertiesStore(defaults: defaults)
    }

    override func tearDownWithError() throws {
        IdentityManager.deletePersistedId(service: service)
        try? FileManager.default.removeItem(at: dir)
        UserDefaults().removePersistentDomain(forName: suiteName)
        try super.tearDownWithError()
    }

    private func makeCore() -> Core {
        Core(optOut: optOut, identityService: service, queueDirectory: dir, userPropertiesStore: store)
    }

    private func start(_ core: Core) {
        core.start(config: AnalyticsDropConfig(
            apiKey: "ad_test", endpoint: URL(string: "http://127.0.0.1:9")!, debug: false))
    }

    private func lastTrack(_ core: Core) throws -> [String: Any] {
        try XCTUnwrap(core.drainQueuedEventsForTesting().last { $0["type"] as? String == "track" })
    }

    // MARK: - Wire

    func testAPropertySetBeforeAnEventRidesOnThatEvent() throws {
        let core = makeCore()
        start(core)
        core.setUserProperties(["ads_campaign_id": "2144346638", "pro": true])
        core.track("after", properties: nil)

        let props = try XCTUnwrap(try lastTrack(core)["userProperties"] as? [String: Any])
        XCTAssertEqual(props["ads_campaign_id"] as? String, "2144346638")
        XCTAssertEqual(props["pro"] as? Bool, true)
    }

    func testAnEmptyBagEncodesNoUserPropertiesField() throws {
        let core = makeCore()
        start(core)
        core.track("plain", properties: nil)

        let event = try lastTrack(core)
        XCTAssertFalse(event.keys.contains("userProperties"))
    }

    func testTwoCallsMergeAndTheSecondWinsASharedKey() throws {
        let core = makeCore()
        start(core)
        core.setUserProperties(["a": "1", "shared": "first"])
        core.setUserProperties(["b": 2, "shared": "second"])
        core.track("t", properties: nil)

        let props = try XCTUnwrap(try lastTrack(core)["userProperties"] as? [String: Any])
        XCTAssertEqual(props["a"] as? String, "1")
        XCTAssertEqual(props["b"] as? Double, 2)
        XCTAssertEqual(props["shared"] as? String, "second")
        XCTAssertEqual(props.count, 3)
    }

    func testTheBagSurvivesANewCoreInstance() throws {
        let first = makeCore()
        start(first)
        first.setUserProperties(["cohort": "dec"])
        _ = first.syncForTesting { true }

        let relaunched = makeCore()
        start(relaunched)
        relaunched.track("t", properties: nil)

        let props = try XCTUnwrap(try lastTrack(relaunched)["userProperties"] as? [String: Any])
        XCTAssertEqual(props["cohort"] as? String, "dec")
    }

    func testSetBeforeStartIsKept() throws {
        let core = makeCore()
        core.setUserProperties(["early": "yes"])
        start(core)
        core.track("t", properties: nil)

        let props = try XCTUnwrap(try lastTrack(core)["userProperties"] as? [String: Any])
        XCTAssertEqual(props["early"] as? String, "yes")
    }

    func testSetWhileOptedOutIsIgnored() {
        optOut.isEnabled = false
        let core = makeCore()
        start(core)
        core.setUserProperties(["x": "1"])
        _ = core.syncForTesting { true }

        XCTAssertTrue(store.load().isEmpty)
    }

    // MARK: - Reset

    func testResetClearsTheBagInMemoryAndOnDisk() throws {
        let core = makeCore()
        start(core)
        core.setUserProperties(["x": "1"])
        core.reset()
        core.track("after", properties: nil)

        let event = try lastTrack(core)
        XCTAssertFalse(event.keys.contains("userProperties"))
        XCTAssertTrue(store.load().isEmpty)
    }

    func testResetBeforeStartClearsThePersistedBag() throws {
        store.save({ var b = UserPropertyBag(); b.merge(["stale": "1"]); return b }())
        let core = makeCore()

        core.reset()
        _ = core.syncForTesting { true }
        XCTAssertTrue(store.load().isEmpty)

        start(core)
        core.track("t", properties: nil)
        XCTAssertFalse(try lastTrack(core).keys.contains("userProperties"))
    }

    // MARK: - Limits

    func testKey51IsDroppedAndTheFirst50StillSend() throws {
        let core = makeCore()
        start(core)
        var fifty: [String: AnalyticsDropValue] = [:]
        for i in 0..<50 { fifty[String(format: "k%02d", i)] = .number(Double(i)) }
        core.setUserProperties(fifty)
        core.setUserProperties(["k50": "over", "k00": "updated"])
        core.track("t", properties: nil)

        let props = try XCTUnwrap(try lastTrack(core)["userProperties"] as? [String: Any])
        XCTAssertEqual(props.count, 50)
        XCTAssertNil(props["k50"])
        XCTAssertEqual(props["k00"] as? String, "updated", "an existing key still updates at the cap")
        XCTAssertEqual(props["k49"] as? Double, 49)
    }

    func testLongKeysAndValuesAreCutToTheLimits() {
        var bag = UserPropertyBag()
        let longKey = String(repeating: "k", count: 65)
        let longValue = String(repeating: "v", count: 1025)
        bag.merge([longKey: .string(longValue)])

        XCTAssertEqual(bag.keys, [String(repeating: "k", count: 64)])
        XCTAssertEqual(bag.dictionary.values.first, .string(String(repeating: "v", count: 1024)))
    }

    func testAnEmptyKeyIsDropped() {
        var bag = UserPropertyBag()
        let dropped = bag.merge(["": "x", "ok": "y"])
        XCTAssertEqual(dropped, [""])
        XCTAssertEqual(bag.keys, ["ok"])
    }

    func testSDKVersionIs040() {
        XCTAssertEqual(SDKInfo.version, "analyticsdrop-ios/0.4.0")
    }
}
