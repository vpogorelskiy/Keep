import AppLock
import AppLockApi
import CoreUtilities

/// `DeviceAuthenticating` backed by androidx's `BiometricPrompt`: biometrics first, the screen lock as fallback.
@MainActor
final class AndroidDeviceAuthenticator: DeviceAuthenticating {
    // MARK: - Public Variables

    var promptMayLeaveApp: Bool { prompt.isScreenOfItsOwn() }

    // MARK: - Public Methods

    func availability() -> AppLockAvailability? {
        switch prompt.method() {
        case Constants.noScreenLock: return .unavailable
        case Constants.fingerprint: return .available(.fingerprint)
        case Constants.face: return .available(.face)
        case Constants.biometrics: return .available(.biometrics)
        case Constants.screenLock: return .available(.passcode)
        case let failure:
            // Not "no screen lock": that would turn App lock off on its own.
            CoreUtilities.Logger.shared.error("[AppLock] Can't tell whether the device has a screen lock: \(failure)")
            return nil
        }
    }

    func authenticate(reason: String) async -> DeviceAuthenticationResult {
        let code: Int = await withCheckedContinuation { continuation in
            let failure = prompt.show(reason) { continuation.resume(returning: $0) }
            if let failure {
                CoreUtilities.Logger.shared.error("[AppLock] The prompt wasn't shown: \(failure)")
                continuation.resume(returning: Constants.notShown)
            }
        }
        guard code != Constants.success else { return .success }
        let result = DeviceAuthenticationResult(biometricPromptError: code)
        if case .failed = result {
            CoreUtilities.Logger.shared.error("[AppLock] Authentication failed: \(code)")
        }
        return result
    }

    // MARK: - Private Variables

    private let prompt = DeviceOwnerPrompt()

    // MARK: - Constants

    /// The answers of `DeviceOwnerPrompt`, which is Kotlin and shares no types with this file.
    private enum Constants {
        static let noScreenLock = "none"
        static let screenLock = "screenLock"
        static let fingerprint = "fingerprint"
        static let face = "face"
        static let biometrics = "biometrics"
        static let success = 0
        /// No code of `BiometricPrompt`: the app had no activity to show the prompt in.
        static let notShown = -1
    }
}
