import Foundation
#if canImport(UIKit)
import UIKit
#endif

// Wire format (§3.6). Encodable only — the SDK never decodes events.

struct WireBatch: Encodable {
    let batch: [WireEvent]
}

struct WireEvent: Encodable {
    let type: String // screen_view | track | identify | session_start | session_end
    let eventId: String
    let anonymousId: String
    let userId: String?
    let sessionId: String
    let seq: Int
    let ts: String
    var screen: WireScreen?
    let event: WireTrack?
    let context: WireContext
    /// Custom user traits (`setUserProperties`). Omitted when none are set. Reserved device-context
    /// keys win over these at ingest.
    var userProperties: [String: AnalyticsDropValue]? = nil
}

struct WireScreen: Encodable {
    let fingerprint: String
    let kind: String // uikit | swiftui | manual
    let thumbnailPng: String?
    /// Inferred display name (type/class derived, never user content — see ScreenNameHint).
    let name: String?
}

struct WireTrack: Encodable {
    let name: String
    let properties: [String: AnalyticsDropValue]?
}

struct WireContext: Encodable {
    let appVersion: String
    let build: String
    let os: String
    let device: String
    let sdk: String
    // Optional keys the JS and Flutter SDKs already send (FlywheelStudio/analyticsdrop#75).
    // Nil values are omitted from the JSON. `screen` is not sent: reading UIScreen needs the
    // main thread, and this snapshot is built on the SDK's serial queue.
    var osVersion: String? = nil
    var deviceModel: String? = nil
    var deviceType: String? = nil
    var manufacturer: String? = nil
    var language: String? = nil
    var locale: String? = nil
    var timezone: String? = nil
    /// The device flag from `setInternal`. Omitted until the app sets it (backend D60).
    var `internal`: Bool? = nil
    /// Build environment: production | testflight | debug (backend D60).
    var environment: String? = nil
}

enum WireEventType: String {
    case screenView = "screen_view"
    case track
    case identify
    case sessionStart = "session_start"
    case sessionEnd = "session_end"
}

enum SDKInfo {
    static let version = "analyticsdrop-ios/0.7.0"
}

/// One-time device/app context snapshot.
enum DeviceContext {
    static let shared: WireContext = build()

    private static func build() -> WireContext {
        let info = Bundle.main.infoDictionary
        let appVersion = info?["CFBundleShortVersionString"] as? String ?? "0"
        let build = info?["CFBundleVersion"] as? String ?? "0"
        #if canImport(UIKit)
        let osVersion = UIDevice.current.systemVersion
        #else
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        #endif
        let machine = hardwareModel()
        let preferred = Locale.preferredLanguages.first
        return WireContext(
            appVersion: appVersion,
            build: build,
            os: "iOS \(osVersion)",
            device: machine,
            sdk: SDKInfo.version,
            osVersion: osVersion,
            deviceModel: deviceModel(machine: machine,
                                     simulatorModel: ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]),
            deviceType: deviceType(),
            manufacturer: "Apple",
            language: preferred.flatMap(language(from:)),
            locale: preferred,
            timezone: TimeZone.current.identifier
        )
    }

    /// The hardware model id, such as `iPhone15,2`. In the simulator `uname` reports the host
    /// CPU (`arm64`), so the simulated model is used instead.
    static func deviceModel(machine: String, simulatorModel: String?) -> String {
        if let simulatorModel, !simulatorModel.isEmpty { return simulatorModel }
        return machine
    }

    /// `en` from `en-US`; nil for an empty tag.
    static func language(from tag: String) -> String? {
        let lang = tag.split(separator: "-").first.map(String.init) ?? ""
        return lang.isEmpty ? nil : lang
    }

    private static func deviceType() -> String {
        #if canImport(UIKit)
        switch UIDevice.current.userInterfaceIdiom {
        case .pad: return "tablet"
        case .tv: return "tv"
        case .mac: return "desktop"
        default: return "phone"
        }
        #else
        return "desktop"
        #endif
    }

    private static func hardwareModel() -> String {
        var sysinfo = utsname()
        uname(&sysinfo)
        let mirror = Mirror(reflecting: sysinfo.machine)
        let id = mirror.children.reduce(into: "") { acc, el in
            if let v = el.value as? Int8, v != 0 { acc.append(Character(UnicodeScalar(UInt8(v)))) }
        }
        return id.isEmpty ? "unknown" : id
    }
}

enum ISO8601 {
    private static let formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    static func string(from date: Date) -> String { formatter.string(from: date) }
}
