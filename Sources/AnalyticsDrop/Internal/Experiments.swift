import Foundation

/// The wire shape of `setExperiment` (backend D81). Mirrors `SDK/core/src/limits.ts` and the
/// backend's `lib/experiments/exposures.ts`; change them together.
enum Experiments {
    /// The track name `setExperiment` sends. The `$` marks it as the SDK's own event.
    static let exposureEvent = "$exposure"
    /// The trait `setExperiment` sets: `exp_<key>`.
    static let traitPrefix = "exp_"
    /// A trait key is at most 64 characters, and the prefix takes 4.
    static let maxKeyLength = 60
    static let maxVariantLength = 64

    private static let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-")

    static func isKey(_ key: String) -> Bool { valid(key, max: maxKeyLength) }
    static func isVariant(_ variant: String) -> Bool { valid(variant, max: maxVariantLength) }

    private static func valid(_ s: String, max: Int) -> Bool {
        !s.isEmpty && s.count <= max && s.unicodeScalars.allSatisfy { allowed.contains($0) }
    }
}
