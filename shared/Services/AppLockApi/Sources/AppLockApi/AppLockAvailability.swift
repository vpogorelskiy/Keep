import Foundation

/// How the device proves its owner. The passcode is always the fallback behind biometrics.
public enum AppLockMethod: Equatable, Sendable {
    case faceID
    case touchID
    case opticID
    /// An Android device whose only biometric sensor reads fingerprints.
    case fingerprint
    /// An Android device that can only recognise a face.
    case face
    /// An Android device with several kinds of biometrics: Android doesn't say which one the user set up.
    case biometrics
    /// No biometrics enrolled: the device passcode only (on Android the PIN, pattern or password).
    case passcode
}

/// Whether App lock can be used on this device.
public enum AppLockAvailability: Equatable, Sendable {
    case available(AppLockMethod)
    /// The device has no passcode, so nothing can protect the app.
    case unavailable

    // MARK: - Public Variables

    public var method: AppLockMethod? {
        if case .available(let method) = self { return method }
        return nil
    }
}
