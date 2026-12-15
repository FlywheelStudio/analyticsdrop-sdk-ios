import XCTest
@testable import AnalyticsDrop

/// The context keys iOS sends, matching the JS and Flutter SDKs (FlywheelStudio/analyticsdrop#75).
final class DeviceContextTests: XCTestCase {
    func testTheSnapshotCarriesTheOptionalKeys() throws {
        let data = try JSONEncoder().encode(DeviceContext.shared)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in ["appVersion", "build", "os", "device", "sdk", "osVersion", "deviceModel",
                    "deviceType", "manufacturer", "timezone"] {
            XCTAssertNotNil(json[key], "missing \(key)")
        }
        XCTAssertEqual(json["manufacturer"] as? String, "Apple")
        XCTAssertEqual(json["timezone"] as? String, TimeZone.current.identifier)
        XCTAssertNil(json["screen"], "screen is not sent from iOS yet")
    }

    func testEveryValueFitsTheIngestLimits() throws {
        // backend/lib/validation.ts: deviceModel 120, deviceType 32, language/locale 35, others 64.
        let c = DeviceContext.shared
        XCTAssertLessThanOrEqual(c.osVersion?.count ?? 0, 64)
        XCTAssertLessThanOrEqual(c.deviceModel?.count ?? 0, 120)
        XCTAssertLessThanOrEqual(c.deviceType?.count ?? 0, 32)
        XCTAssertLessThanOrEqual(c.language?.count ?? 0, 35)
        XCTAssertLessThanOrEqual(c.locale?.count ?? 0, 35)
        XCTAssertLessThanOrEqual(c.timezone?.count ?? 0, 64)
    }

    func testTheSimulatorReportsTheSimulatedModelNotTheHostCPU() {
        XCTAssertEqual(DeviceContext.deviceModel(machine: "arm64", simulatorModel: "iPhone17,1"), "iPhone17,1")
        XCTAssertEqual(DeviceContext.deviceModel(machine: "iPhone15,2", simulatorModel: nil), "iPhone15,2")
        XCTAssertEqual(DeviceContext.deviceModel(machine: "iPhone15,2", simulatorModel: ""), "iPhone15,2")
    }

    func testLanguageIsThePrimarySubtag() {
        XCTAssertEqual(DeviceContext.language(from: "en-US"), "en")
        XCTAssertEqual(DeviceContext.language(from: "zh-Hans-CN"), "zh")
        XCTAssertEqual(DeviceContext.language(from: "fr"), "fr")
        XCTAssertNil(DeviceContext.language(from: ""))
    }
}
