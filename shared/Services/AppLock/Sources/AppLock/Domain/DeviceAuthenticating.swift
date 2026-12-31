import AppLockApi
import Foundation

/// The outcome of asking the device owner to authenticate.
public enum DeviceAuthenticationResult: Equatable, Sendable {
    case success
    /// The user, the system or another app dismissed the prompt.
    case cancelled
    /// The device has no passcode any more, so it can't authenticate anyone.
    case unavailable
    /// A technical failure, with the system's error code: `LAError.Code` on iOS, `BiometricPrompt`'s on Android.
    case failed(code: Int)
}

/// Biometrics or the device passcode: `LAPolicy.deviceOwnerAuthentication` on iOS, `BiometricPrompt` on Android.
@MainActor
public protocol DeviceAuthenticating {
    /// Whether the prompt can be a screen of its own that sends the app to the background: the PIN screen of
    /// Android 9 and 10. Coming back from it isn't a new visit.
    var promptMayLeaveApp: Bool { get }

    /// What the device offers, or `nil` when the system couldn't tell (an error other than "no passcode",
    /// e.g. while the app isn't interactive). Callers keep what they knew then.
    func availability() -> AppLockAvailability?
    func authenticate(reason: String) async -> DeviceAuthenticationResult
}

public extension DeviceAuthenticating {
    var promptMayLeaveApp: Bool { false }
}
