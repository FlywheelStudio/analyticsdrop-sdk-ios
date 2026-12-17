import XCTest
import AnalyticsDrop // no @testable: an app's own test target sees only this

/// Test mode through the public API only (decision 008, #77 in the monorepo).
final class TestModePublicTests: XCTestCase {
    override func setUp() {
        super.setUp()
        AnalyticsDrop.startForTesting()
    }

    override func tearDown() {
        AnalyticsDrop.resetForTesting()
        super.tearDown()
    }

    private var types: [String] { AnalyticsDrop.capturedEvents.map(\.type) }

    func testCapturedEventsMatchTheCallsInOrder() {
        AnalyticsDrop.setUserProperties(["plan": "pro"])
        AnalyticsDrop.identify("cust_1")
        AnalyticsDrop.track("purchase", properties: ["value": 9.99, "sku": "a"])
        AnalyticsDrop.setScreenName("Paywall")

        XCTAssertEqual(types, ["session_start", "identify", "track", "screen_view"])
        let track = AnalyticsDrop.capturedEvents[2]
        XCTAssertEqual(track.name, "purchase")
        XCTAssertEqual(track.properties, ["value": 9.99, "sku": "a"])
        XCTAssertEqual(track.userProperties, ["plan": "pro"])
        XCTAssertEqual(track.userId, "cust_1")
        XCTAssertEqual(track.seq, 3)
        XCTAssertFalse(track.anonymousId.isEmpty)
        XCTAssertEqual(AnalyticsDrop.capturedEvents[3].name, "Paywall")
        XCTAssertEqual(Set(AnalyticsDrop.capturedEvents.map(\.sessionId)).count, 1)
    }

    func testResetReappliesNothingByItself() throws {
        AnalyticsDrop.setUserProperties(["plan": "pro"])
        AnalyticsDrop.identify("cust_1")
        AnalyticsDrop.track("before")
        AnalyticsDrop.reset()
        AnalyticsDrop.track("after")

        XCTAssertEqual(types, ["session_start", "identify", "track", "session_end", "session_start", "track"])
        let before = try XCTUnwrap(AnalyticsDrop.capturedEvents.first { $0.name == "before" })
        let after = try XCTUnwrap(AnalyticsDrop.capturedEvents.first { $0.name == "after" })
        XCTAssertNil(after.userId)
        XCTAssertNil(after.userProperties)
        XCTAssertNotEqual(after.anonymousId, before.anonymousId)
        XCTAssertNotEqual(after.sessionId, before.sessionId)
    }

    func testStartAfterStartForTestingDoesNothing() {
        AnalyticsDrop.start(apiKey: "k", endpoint: URL(string: "http://127.0.0.1:9")!)
        AnalyticsDrop.track("x")
        XCTAssertEqual(types, ["session_start", "track"])
    }

    func testResetForTestingClearsEventsAndState() throws {
        AnalyticsDrop.identify("u")
        AnalyticsDrop.setUserProperties(["plan": "pro"])
        AnalyticsDrop.setEnabled(false)
        AnalyticsDrop.track("dropped")
        XCTAssertFalse(AnalyticsDrop.isEnabled)
        let anon = try XCTUnwrap(AnalyticsDrop.capturedEvents.first?.anonymousId)

        AnalyticsDrop.resetForTesting()
        XCTAssertTrue(AnalyticsDrop.capturedEvents.isEmpty)
        XCTAssertTrue(AnalyticsDrop.isEnabled)

        AnalyticsDrop.track("y")
        let y = try XCTUnwrap(AnalyticsDrop.capturedEvents.last)
        XCTAssertEqual(AnalyticsDrop.capturedEvents.first?.seq, 1)
        XCTAssertNil(y.userId)
        XCTAssertNil(y.userProperties)
        XCTAssertNotEqual(y.anonymousId, anon)
    }

    func testSetEnabledFalseStopsCaptureInMemory() {
        AnalyticsDrop.setEnabled(false)
        AnalyticsDrop.track("x")
        XCTAssertTrue(AnalyticsDrop.capturedEvents.isEmpty)
        AnalyticsDrop.setEnabled(true)
        AnalyticsDrop.track("y")
        XCTAssertEqual(AnalyticsDrop.capturedEvents.map(\.name), [nil, "y"])
    }

    func testASecondStartForTestingStartsClean() {
        AnalyticsDrop.track("x")
        AnalyticsDrop.startForTesting()
        XCTAssertTrue(AnalyticsDrop.capturedEvents.isEmpty)
    }

    /// The acceptance case from #77: Primus's attribution fires once across two launches.
    func testInstallAttributedFiresOnceAcrossTwoSimulatedLaunches() {
        var appDefaults: [String: Bool] = [:]
        func launch() {
            if appDefaults["attributed"] != true {
                AnalyticsDrop.track("install_attributed", properties: ["campaign": "c1"])
                appDefaults["attributed"] = true
            }
            AnalyticsDrop.setUserProperties(["ads_campaign_id": "c1"])
        }
        launch()
        AnalyticsDrop.reset()
        launch()
        AnalyticsDrop.track("app_open")

        XCTAssertEqual(AnalyticsDrop.capturedEvents.filter { $0.name == "install_attributed" }.count, 1)
        XCTAssertEqual(AnalyticsDrop.capturedEvents.last?.userProperties, ["ads_campaign_id": "c1"])
    }
}
