import Foundation

/// Ingest caps for `setUserProperties`. Keep in sync with `SDK/core/src/limits.ts` and
/// `backend/lib/validation.ts` in FlywheelStudio/analyticsdrop.
///
/// The bag rides on every event, so it is bounded once, at merge time. An unbounded bag would
/// put every later event over a server cap.
enum UserPropertyLimits {
    static let maxKeys = 50
    static let maxKeyLength = 64
    static let maxValueLength = 1024
}

/// An insertion-ordered bag of custom user traits. Order decides which keys survive the 50-key
/// cap: keys already in the bag keep their place, and new keys are added at the end.
struct UserPropertyBag: Codable, Equatable {
    private(set) var keys: [String] = []
    private(set) var values: [String: AnalyticsDropValue] = [:]

    var isEmpty: Bool { keys.isEmpty }
    var dictionary: [String: AnalyticsDropValue] { values }

    /// Shallow-merge `properties` into the bag. The last write wins for each key.
    ///
    /// Empty keys are dropped. Keys are cut at 64 characters and string values at 1024. A new key
    /// that would make the bag exceed 50 keys is dropped; an existing key always updates.
    /// The new keys are taken in sorted order, so the same input always keeps the same keys.
    /// - Returns: the raw keys that were dropped.
    @discardableResult
    mutating func merge(_ properties: [String: AnalyticsDropValue]) -> [String] {
        var dropped: [String] = []
        for rawKey in properties.keys.sorted() {
            guard let raw = properties[rawKey] else { continue }
            guard !rawKey.isEmpty else { dropped.append(rawKey); continue }
            let key = String(rawKey.prefix(UserPropertyLimits.maxKeyLength))
            let value: AnalyticsDropValue
            if case .string(let s) = raw {
                value = .string(String(s.prefix(UserPropertyLimits.maxValueLength)))
            } else {
                value = raw
            }
            if values[key] == nil {
                guard keys.count < UserPropertyLimits.maxKeys else { dropped.append(rawKey); continue }
                keys.append(key)
            }
            values[key] = value
        }
        return dropped
    }
}

/// Persists the user-property bag, so traits set on one launch still ride on events after a
/// relaunch. This differs from the JavaScript core SDK, which keeps the bag in memory only.
struct UserPropertiesStore {
    static let defaultsKey = "dev.analyticsdrop.userProperties"
    static let shared = UserPropertiesStore()

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> UserPropertyBag {
        guard let data = defaults.data(forKey: Self.defaultsKey),
              let bag = try? JSONDecoder().decode(UserPropertyBag.self, from: data) else {
            return UserPropertyBag()
        }
        return bag
    }

    func save(_ bag: UserPropertyBag) {
        if bag.isEmpty {
            clear()
        } else if let data = try? JSONEncoder().encode(bag) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }

    func clear() {
        defaults.removeObject(forKey: Self.defaultsKey)
    }
}
