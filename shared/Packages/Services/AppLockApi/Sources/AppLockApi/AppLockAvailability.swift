import Foundation

/// How the device proves its owner. The passcode is always the fallback behind biometrics.
public enum AppLockMethod: Equatable, Sendable {
    case faceID
    case touchID
    case opticID
    /// No biometrics enrolled: the device passcode only.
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
