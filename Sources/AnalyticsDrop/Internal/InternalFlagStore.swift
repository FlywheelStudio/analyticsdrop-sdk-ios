import Foundation

/// Persists the device's internal flag (`AnalyticsDrop.setInternal`, backend D60). The flag
/// belongs to the device, not the user: `reset()` never clears it, because a team phone stays a
/// team phone after logout. `nil` until the app sets it, and then the wire omits it.
struct InternalFlagStore {
    static let defaultsKey = "dev.analyticsdrop.internal"
    static let shared = InternalFlagStore()

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var value: Bool? {
        get { defaults.object(forKey: Self.defaultsKey) == nil ? nil : defaults.bool(forKey: Self.defaultsKey) }
        nonmutating set {
            if let newValue { defaults.set(newValue, forKey: Self.defaultsKey) } else { defaults.removeObject(forKey: Self.defaultsKey) }
        }
    }
}

extension AnalyticsDropEnvironment {
    /// Detect the build environment (D60).
    /// - `debug`: a DEBUG build, the simulator, or an XCTest run.
    /// - `testflight`: the App Store receipt is a sandbox receipt (TestFlight and Xcode installs).
    /// - `production`: otherwise.
    static func detect(
        isDebugBuild: Bool = AnalyticsDropEnvironment.isDebugBuild,
        isSimulator: Bool = AnalyticsDropEnvironment.isSimulator,
        isXCTest: Bool = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil,
        receiptName: String? = Bundle.main.appStoreReceiptURL?.lastPathComponent
    ) -> AnalyticsDropEnvironment {
        if isDebugBuild || isSimulator || isXCTest { return .debug }
        if receiptName == "sandboxReceipt" { return .testflight }
        return .production
    }

    static var isDebugBuild: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }
}
