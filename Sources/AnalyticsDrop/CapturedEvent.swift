import Foundation

/// One event the SDK emitted in test mode (`AnalyticsDrop.startForTesting()`, decision 008).
///
/// The field names are the wire format's. `name` and `properties` come up from the wire's nested
/// `event` (track) or `screen` (screen view).
public struct CapturedEvent: Equatable {
    /// `track`, `identify`, `screen_view`, `session_start` or `session_end`.
    public let type: String
    /// The event name for `track`; the screen name (or fingerprint) for `screen_view`.
    public let name: String?
    /// The properties passed to `track`.
    public let properties: [String: AnalyticsDropValue]?
    /// The user properties the event carried. `nil` when none were set.
    public let userProperties: [String: AnalyticsDropValue]?
    /// The user ID from `identify`. `nil` before `identify` and after `reset()`.
    public let userId: String?
    /// The in-memory anonymous ID. `reset()` changes it.
    public let anonymousId: String
    /// The session the event belongs to.
    public let sessionId: String
    /// The event's position in its session, from 1.
    public let seq: Int
    /// When the event was emitted (ISO 8601).
    public let ts: String

    init(_ e: WireEvent) {
        type = e.type
        switch e.type {
        case WireEventType.track.rawValue: name = e.event?.name
        case WireEventType.screenView.rawValue: name = e.screen?.name ?? e.screen?.fingerprint
        default: name = nil
        }
        properties = e.event?.properties
        userProperties = e.userProperties
        userId = e.userId
        anonymousId = e.anonymousId
        sessionId = e.sessionId
        seq = e.seq
        ts = e.ts
    }
}
