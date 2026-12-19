import Foundation

/// The App lock option as one value, so "on" never comes without a way to unlock.
public struct AppLockSettings: Equatable, Sendable {
    // MARK: - Public Variables

    public static let off = AppLockSettings(isEnabled: false, delay: .immediately, availability: .unavailable)

    /// Always `false` while `availability` is `.unavailable`: without a passcode nothing could unlock.
    public let isEnabled: Bool
    public let delay: AppLockDelay
    public let availability: AppLockAvailability

    // MARK: - Constructors

    public init(
        isEnabled: Bool,
        delay: AppLockDelay,
        availability: AppLockAvailability
    ) {
        self.isEnabled = isEnabled && availability != .unavailable
        self.delay = delay
        self.availability = availability
    }
}
