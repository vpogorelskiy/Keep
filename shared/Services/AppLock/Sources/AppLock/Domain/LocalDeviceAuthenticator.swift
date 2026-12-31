#if os(iOS)
import AppLockApi
import CoreUtilities
import Foundation
import LocalAuthentication

/// `DeviceAuthenticating` backed by LocalAuthentication: biometrics first, the passcode as fallback.
@MainActor
final class LocalDeviceAuthenticator: DeviceAuthenticating {
    // MARK: - Public Methods

    func availability() -> AppLockAvailability? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return Self.availability(whenCanEvaluateFailedWith: error)
        }
        // `biometryType` is set by `canEvaluatePolicy`. Biometrics that aren't enrolled fall back to
        // the passcode, so only an enrolled type counts.
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
            return .available(.passcode)
        }
        switch context.biometryType {
        case .faceID: return .available(.faceID)
        case .touchID: return .available(.touchID)
        case .opticID: return .available(.opticID)
        case .none: return .available(.passcode)
        @unknown default: return .available(.passcode)
        }
    }

    /// Only a missing passcode makes App lock unavailable. Any other failure says nothing about the
    /// device, and treating it as "no passcode" would turn App lock off on its own.
    nonisolated static func availability(whenCanEvaluateFailedWith error: NSError?) -> AppLockAvailability? {
        if let error, error.domain == LAErrorDomain, error.code == LAError.Code.passcodeNotSet.rawValue {
            return .unavailable
        }
        Logger.shared.error("[AppLock] Can't tell whether the device has a passcode: \(String(describing: error))")
        return nil
    }

    func authenticate(reason: String) async -> DeviceAuthenticationResult {
        let context = LAContext()
        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return success ? .success : .failed(code: LAError.Code.authenticationFailed.rawValue)
        } catch let error as LAError {
            return Self.result(for: error)
        } catch {
            Logger.shared.error("[AppLock] Authentication failed: \(error.localizedDescription)")
            return .failed(code: (error as NSError).code)
        }
    }
}

// MARK: - Private Methods

private extension LocalDeviceAuthenticator {
    static func result(for error: LAError) -> DeviceAuthenticationResult {
        switch error.code {
        case .userCancel, .systemCancel, .appCancel, .userFallback:
            return .cancelled
        case .passcodeNotSet:
            return .unavailable
        default:
            Logger.shared.error("[AppLock] Authentication failed: \(error.code.rawValue)")
            return .failed(code: error.code.rawValue)
        }
    }
}
#endif
