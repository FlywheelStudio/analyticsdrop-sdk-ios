import XCTest
import AnalyticsDrop // public API only, as an app's own test target sees it

/// `setExperiment` (backend D81). The same call script and expectations as
/// `SDK/core/test/experiment.test.js` and the Flutter `experiment_test.dart`.
final class ExperimentTests: XCTestCase {
    override func setUp() {
        super.setUp()
        AnalyticsDrop.startForTesting()
    }

    override func tearDown() {
        AnalyticsDrop.resetForTesting()
        super.tearDown()
    }

    private var tracks: [CapturedEvent] { AnalyticsDrop.capturedEvents.filter { $0.type == "track" } }

    func testSendsOneExposureEventAndSetsTheTrait() {
        AnalyticsDrop.track("before")
        AnalyticsDrop.setExperiment("paywall_annual_first", variant: "annual_first")
        AnalyticsDrop.track("after")

        XCTAssertEqual(tracks.map(\.name), ["before", "$exposure", "after"])
        XCTAssertNil(tracks[0].userProperties)
        XCTAssertEqual(tracks[1].properties, ["key": "paywall_annual_first", "variant": "annual_first"])
        XCTAssertEqual(tracks[1].userProperties, ["exp_paywall_annual_first": "annual_first"])
        XCTAssertEqual(tracks[2].userProperties, ["exp_paywall_annual_first": "annual_first"])
    }

    func testKeepsOtherTraitsAndOverwritesItsOwnKey() {
        AnalyticsDrop.setUserProperties(["plan": "pro"])
        AnalyticsDrop.setExperiment("k", variant: "a")
        AnalyticsDrop.setExperiment("k", variant: "b")

        XCTAssertEqual(tracks.last?.userProperties, ["plan": "pro", "exp_k": "b"])
        XCTAssertEqual(tracks.filter { $0.name == "$exposure" }.count, 2)
    }

    func testInvalidKeyOrVariantIsIgnored() {
        for (key, variant) in [("", "a"), (String(repeating: "x", count: 61), "a"), ("has space", "a"),
                               ("k", ""), ("k", String(repeating: "v", count: 65)), ("k", "a/b")] {
            AnalyticsDrop.setExperiment(key, variant: variant)
        }
        AnalyticsDrop.setExperiment(String(repeating: "x", count: 60), variant: String(repeating: "v", count: 64))

        let exposures = tracks.filter { $0.name == "$exposure" }
        XCTAssertEqual(exposures.count, 1)
        XCTAssertEqual(exposures.first?.userProperties.map { Array($0.keys) }, ["exp_" + String(repeating: "x", count: 60)])
    }
}
