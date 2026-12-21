import XCTest
@testable import AnalyticsDrop

/// Apple's own controllers (password save sheet, AutoFill, contact picker) showed up as Primus
/// screens on 2026-12-21. Their classes live in system framework bundles; app screens never do.
final class SystemFrameworkTests: XCTestCase {
    func testSystemFrameworkPathsAreSystem() {
        XCTAssertTrue(SystemFramework.isSystemPath("/System/Library/Frameworks/ContactsUI.framework"))
        XCTAssertTrue(SystemFramework.isSystemPath("/System/Library/PrivateFrameworks/AutoFillUI.framework"))
        XCTAssertTrue(SystemFramework.isSystemPath("/usr/lib/swift"))
        XCTAssertTrue(SystemFramework.isSystemPath(
            "/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS.simruntime/Contents/Resources/RuntimeRoot/System/Library/Frameworks/SafariServices.framework"))
    }

    func testAppBundlesAreNotSystem() {
        XCTAssertFalse(SystemFramework.isSystemPath("/private/var/containers/Bundle/Application/1B2C/Primus.app"))
        XCTAssertFalse(SystemFramework.isSystemPath("/private/var/containers/Bundle/Application/1B2C/Primus.app/Frameworks/Paywall.framework"))
        XCTAssertFalse(SystemFramework.isSystemPath(
            "/Users/dev/Library/Developer/CoreSimulator/Devices/9F1E/data/Containers/Bundle/Application/77AA/Primus.app"))
    }
}
