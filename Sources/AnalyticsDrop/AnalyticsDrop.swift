import Foundation

/// The entire public surface of the AnalyticsDrop SDK.
///
/// Integrate in one line at app launch:
/// ```swift
/// AnalyticsDrop.start(apiKey: "ad_test_…", endpoint: URL(string: "https://your-ingest-host")!)
/// ```
///
/// Screen capture comes from `start()` alone (it installs the `viewDidAppear` swizzle). The
/// SwiftUI `.analyticsDropTracked()` modifier is a forward-compatible no-op in 0.2.x.
public enum AnalyticsDrop {
    /// Call once, as early as possible (App init / AppDelegate).
    /// - Parameters:
    ///   - apiKey: Your app's ingest key (`X-AnalyticsDrop-Key`).
    ///   - endpoint: Base URL of your ingest backend, e.g. `https://ingest.example.com` or
    ///     `http://localhost:3100` in dev. Required: there is no hosted default yet, and a
    ///     placeholder default meant an omitted argument silently sent every batch nowhere (#2).
    ///   - debug: When true, logs SDK activity to the console.
    ///   - environment: The build environment to report. `nil` (the default) detects it.
    public static func start(
        apiKey: String,
        endpoint: URL,
        debug: Bool = false,
        environment: AnalyticsDropEnvironment? = nil
    ) {
        Core.startCalled = true
        var config = AnalyticsDropConfig(apiKey: apiKey, endpoint: endpoint, debug: debug)
        config.environment = environment
        Core.shared.start(config: config)
    }

    /// Mark this device as a team or test device (`true`), or count it again (`false`).
    ///
    /// Its events are still sent; AnalyticsDrop leaves the device out of every report. The flag
    /// belongs to the device, not the user: it persists across launches and `reset()` does not
    /// clear it. Debug builds, the simulator and XCTest runs are left out automatically (see
    /// `AnalyticsDropEnvironment`). Safe to call before `start()`.
    public static func setInternal(_ isInternal: Bool) {
        Core.shared.setInternal(isInternal)
    }

    /// Turn collection on or off at runtime — for a "share usage data" settings toggle, a consent
    /// prompt answered after launch, or a server-side kill switch.
    ///
    /// Disabling stops all emission, discards everything pending (in memory and on disk — an
    /// opted-out user must not ship their backlog later), and ends the session. Enabling starts a
    /// fresh session; no relaunch needed either way. The choice is persisted, so later launches
    /// honour it before any event is recorded.
    ///
    /// Note: *not calling* `start()` remains the strongest form of off — no swizzle is installed
    /// and no queue exists. Prefer it when the decision can be made at launch (build gating).
    public static func setEnabled(_ enabled: Bool) {
        Core.shared.setEnabled(enabled)
    }

    /// Whether collection is currently enabled. `true` unless `setEnabled(false)` was called
    /// (on this run or a previous one).
    public static var isEnabled: Bool { Core.isCollectionEnabled }

    /// Link the customer's own user ID. Triggers identity stitching server-side.
    public static func identify(_ userId: String) {
        Core.shared.identify(userId)
    }

    /// Forget the current user and start a new anonymous identity. Call it when the user logs out,
    /// and after an account deletion succeeds.
    ///
    /// Ends the current session under the old identity, clears the `identify` user ID, and rotates
    /// the anonymous device ID (persisted, so it survives relaunch). Without it, the next account
    /// on the same device shares the old anonymous ID, and server-side identity stitching merges
    /// the two users' histories. Events already queued keep the identity they were recorded
    /// under and still upload. A new session starts at once if the app is in the foreground.
    ///
    /// Safe to call before `start()` or while collection is disabled: it rotates the persisted ID
    /// and emits nothing.
    public static func reset() {
        Core.shared.reset()
    }

    /// Attach custom user traits, such as `["plan": "pro"]`. They ride on every later event as
    /// `userProperties`, and the backend folds them into the user's metadata, so funnels and
    /// event queries can filter and group by them.
    ///
    /// Each call shallow-merges into the stored traits; the last write wins for each key. The
    /// traits persist across launches. `reset()` clears them. Values must be scalars. Limits match
    /// the backend: at most 50 keys, keys cut at 64 characters, string values cut at 1024, empty
    /// keys dropped. Device-context keys (`appVersion`, `os`, `device`, `locale`, …) are reserved
    /// and lose to the device value at ingest, so use product names like `plan` or `cohort`.
    ///
    /// Safe to call before `start()`. Ignored while collection is disabled.
    public static func setUserProperties(_ properties: [String: AnalyticsDropValue]) {
        Core.shared.setUserProperties(properties)
    }

    /// Record that this user sees `variant` of the A/B test `key` (backend D75).
    ///
    /// Call it once, at the moment the user sees the variant. Your own flag system still decides
    /// who gets which one. It sets the trait `exp_<key>` to `variant` and sends one `$exposure`
    /// track event with `["key": key, "variant": variant]`. The backend counts the first variant
    /// a user saw; a user who later sees another one is left out of the numbers.
    ///
    /// `key`: 1–60 characters; `variant`: 1–64. Both use letters, digits, `_`, `-` and `.`. An
    /// invalid call is ignored, with a debug log. Safe to call before `start()`.
    public static func setExperiment(_ key: String, variant: String) {
        Core.shared.setExperiment(key, variant: variant)
    }

    /// Manual conversion event. Deliberately minimal.
    public static func track(_ event: String, properties: [String: AnalyticsDropValue]? = nil) {
        Core.shared.track(event, properties: properties)
    }

    /// Override the auto-detected screen name for the current screen (emits a `manual` screen view).
    public static func setScreenName(_ name: String) {
        Core.shared.setScreenName(name)
    }

    // MARK: - Test mode

    /// Switch to test mode, for your app's unit tests. The SDK then keeps events in memory, where
    /// `capturedEvents` reads them. Nothing is sent. Nothing is written to the Keychain,
    /// `UserDefaults` or disk: identity, user properties, the internal flag and `setEnabled` live
    /// in memory only. No screen-capture swizzle is installed.
    ///
    /// Call it in `setUp()`:
    /// ```swift
    /// AnalyticsDrop.startForTesting()
    /// AppAnalytics.didFinishOnboarding()            // your code calls AnalyticsDrop.track(…)
    /// XCTAssertEqual(AnalyticsDrop.capturedEvents.filter { $0.type == "track" }.map(\.name),
    ///                ["onboarding_done"])
    /// ```
    ///
    /// Test mode lasts for the process: a later `start()` does nothing. When `start()` already ran
    /// (a test host app calls it at launch), this stops that client: its unsent events stay in
    /// memory unsent, its files stay on disk, and events it already sent stay sent. To send nothing
    /// from a test host, also skip `start()` when tests run. A second call clears the captured
    /// events and the identity, the same as `resetForTesting()`. The first event opens a session,
    /// so `capturedEvents` starts with a `session_start`.
    public static func startForTesting() {
        Core.startForTesting()
    }

    /// The events emitted since `startForTesting()` or the last `resetForTesting()`, oldest first.
    /// Reading it waits for calls made before it, so a test can assert right after a `track`.
    /// Empty outside test mode.
    public static var capturedEvents: [CapturedEvent] {
        Core.capturedEvents
    }

    /// In test mode: forget the captured events, the identity, the user properties, the internal
    /// flag, the `setEnabled` choice and the session. The SDK stays in test mode. Outside test mode
    /// it does nothing.
    public static func resetForTesting() {
        Core.resetForTesting()
    }
}

/// A JSON-scalar value usable in `track` properties.
public enum AnalyticsDropValue: Codable, Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) {
            self = .bool(b)
        } else if let n = try? c.decode(Double.self) {
            self = .number(n)
        } else {
            self = .string(try c.decode(String.self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        }
    }
}

extension AnalyticsDropValue: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) { self = .string(value) }
}
extension AnalyticsDropValue: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Int) { self = .number(Double(value)) }
}
extension AnalyticsDropValue: ExpressibleByFloatLiteral {
    public init(floatLiteral value: Double) { self = .number(value) }
}
extension AnalyticsDropValue: ExpressibleByBooleanLiteral {
    public init(booleanLiteral value: Bool) { self = .bool(value) }
}

/// Where this build runs. Sent with every event; AnalyticsDrop leaves `debug` devices out of the
/// numbers. `start()` detects it unless you pass one.
public enum AnalyticsDropEnvironment: String, Sendable {
    /// An App Store install.
    case production
    /// A TestFlight build (a sandbox App Store receipt).
    case testflight
    /// A DEBUG build, the simulator, or an XCTest run.
    case debug
}
