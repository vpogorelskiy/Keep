import Foundation

/// The user's answer to "Share usage statistics" (ADR 0050). Covers Firebase Analytics and
/// Crashlytics together. Stored per device, never in the space file.
public enum AnalyticsConsent: String, Sendable {
    /// Not answered yet: nothing is collected, and the app asks on launch.
    case notAsked = "not_asked"
    /// Share: Analytics and crash reports are collected.
    case shared = "shared"
    /// Not now, or turned off in Settings: nothing is collected.
    case notShared = "not_shared"

    // MARK: - Public Variables

    /// Whether Analytics and crash reports may be collected.
    public var allowsCollection: Bool {
        self == .shared
    }
}
