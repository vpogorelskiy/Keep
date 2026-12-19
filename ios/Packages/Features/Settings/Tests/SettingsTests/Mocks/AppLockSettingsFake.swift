import AppLockApi

/// `AppLockSettingsManaging` without LocalAuthentication: authentication returns `authenticates`.
@MainActor
final class AppLockSettingsFake: AppLockSettingsManaging {
    // MARK: - Public Variables

    var isEnabled = false
    var delay: AppLockDelay = .immediately
    var availability: AppLockAvailability = .available(.faceID)
    var settings: AppLockSettings {
        AppLockSettings(isEnabled: isEnabled, delay: delay, availability: availability)
    }
    /// What the next prompt answers.
    var authenticates = true
    /// Availability after the next prompt, e.g. `.unavailable` when the passcode was removed meanwhile.
    var availabilityAfterPrompt: AppLockAvailability?
    private(set) var reasons: [String] = []
    private(set) var refreshCount = 0

    // MARK: - Public Methods

    func refreshAvailability() {
        refreshCount += 1
    }

    func setEnabled(_ isEnabled: Bool, reason: String) async -> Bool {
        reasons.append(reason)
        if let availabilityAfterPrompt {
            availability = availabilityAfterPrompt
        }
        guard authenticates else { return false }
        self.isEnabled = isEnabled
        return true
    }

    func setDelay(_ delay: AppLockDelay) {
        self.delay = delay
    }
}
