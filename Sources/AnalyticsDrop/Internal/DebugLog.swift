import Foundation

/// Debug-mode logging (backend D68). Every SDK log line goes through `emit`, which callers reach
/// only when `debug` is true. Production builds stay silent.
enum DebugLog {
    private static let lock = NSLock()
    private static var _sink: ((String) -> Void)?

    /// Test hook: receives each log line instead of `print`. Internal, not public API.
    static var sink: ((String) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return _sink }
        set { lock.lock(); _sink = newValue; lock.unlock() }
    }

    static func emit(_ message: String) {
        let line = "[AnalyticsDrop] \(message)"
        if let sink { sink(line) } else { print(line) }
    }

    /// The JSON of one event as it will be sent, for the debug log. The thumbnail is left out: it
    /// is a redacted image, but it is large and the privacy rule says logs carry no screen content.
    /// The SDK captures no screen text, so nothing else needs removing.
    static func eventJSON(_ event: WireEvent) -> String? {
        var copy = event
        if let s = event.screen, s.thumbnailPng != nil {
            copy.screen = WireScreen(fingerprint: s.fingerprint, kind: s.kind, thumbnailPng: nil, name: s.name)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(copy) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// The log line for a 2xx ingest response body: the `report` (D68) plus `skipped`/`reasons`
    /// when present. Nil when the backend sent neither (an older backend) or the body is not JSON.
    static func ingestLine(_ body: Data?) -> String? {
        guard let body,
              let obj = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        else { return nil }
        var out: [String: Any] = [:]
        if let report = obj["report"] { out["report"] = report }
        if let skipped = obj["skipped"] as? Int, skipped > 0 {
            out["skipped"] = skipped
            if let reasons = obj["reasons"] as? [Any] { out["reasons"] = reasons }
        }
        guard !out.isEmpty,
              JSONSerialization.isValidJSONObject(out),
              let data = try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8)
        else { return nil }
        return "ingest \(text)"
    }
}
