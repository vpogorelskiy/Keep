import AppLockApi

public extension AppLockAvailability {
    /// What Android's prompt can ask for, from the word the app's Kotlin code uses for it (`DeviceOwnerPrompt.method()`).
    ///
    /// Here and not in the Android app, so that its tests run on both platforms. Any other word is `nil`, "not known":
    /// taking it for "no screen lock" would turn App lock off.
    init?(deviceOwnerMethod method: String) {
        switch method {
        case "none": self = .unavailable
        case "screenLock": self = .available(.passcode)
        case "fingerprint": self = .available(.fingerprint)
        case "face": self = .available(.face)
        case "biometrics": self = .available(.biometrics)
        default: return nil
        }
    }
}
