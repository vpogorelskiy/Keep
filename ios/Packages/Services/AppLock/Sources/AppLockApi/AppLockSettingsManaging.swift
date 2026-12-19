import Foundation

/// The App lock option as Settings sees it. Device-only: never part of the synced document.
@MainActor
public protocol AppLockSettingsManaging: AnyObject {
    var settings: AppLockSettings { get }

    /// Re-reads whether the device has biometrics or a passcode.
    ///
    /// Both can change while the app runs. Turns App lock off when the device no longer has a passcode.
    func refreshAvailability()

    /// Turns App lock on or off after the owner authenticates.
    ///
    /// - Returns: `false` when the owner didn't authenticate and the value stays as it was; `true`
    ///   otherwise, including when App lock is already in the requested state.
    /// - Parameter reason: Shown by the system under Touch ID and on the passcode screen.
    func setEnabled(_ isEnabled: Bool, reason: String) async -> Bool

    func setDelay(_ delay: AppLockDelay)
}
