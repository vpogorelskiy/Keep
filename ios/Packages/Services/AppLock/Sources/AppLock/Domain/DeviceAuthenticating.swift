import AppLockApi
import Foundation

/// The outcome of asking the device owner to authenticate.
public enum DeviceAuthenticationResult: Equatable, Sendable {
    case success
    /// The user, the system or another app dismissed the prompt.
    case cancelled
    /// The device has no passcode any more, so it can't authenticate anyone.
    case unavailable
    /// A technical failure, with LocalAuthentication's error code (`LAError.Code` raw value).
    case failed(code: Int)
}

/// Face ID, Touch ID or the device passcode (`LAPolicy.deviceOwnerAuthentication`).
@MainActor
public protocol DeviceAuthenticating {
    /// What the device offers, or `nil` when LocalAuthentication couldn't tell (an error other than
    /// "no passcode", e.g. while the app isn't interactive). Callers keep what they knew then.
    func availability() -> AppLockAvailability?
    func authenticate(reason: String) async -> DeviceAuthenticationResult
}
