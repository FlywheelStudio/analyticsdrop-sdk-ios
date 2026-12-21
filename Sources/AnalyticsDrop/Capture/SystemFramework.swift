import Foundation

/// Whether a bundle path belongs to Apple's system frameworks. Screens whose controller class lives
/// there (the password save sheet, AutoFill, the contact picker) are Apple's, not the app's, and are
/// not captured. App code and embedded frameworks live in the app's own bundle, never under these.
enum SystemFramework {
    static func isSystemPath(_ path: String) -> Bool {
        // Device: /System/Library/…, /usr/lib/…. Simulator: …/RuntimeRoot/System/Library/….
        return path.hasPrefix("/System/") || path.hasPrefix("/usr/lib/") || path.contains("/System/Library/")
    }
}
