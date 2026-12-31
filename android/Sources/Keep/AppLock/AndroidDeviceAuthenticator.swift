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
        let method = prompt.method()
        guard let availability = AppLockAvailability(deviceOwnerMethod: method) else {
            // Not "no screen lock": that would turn App lock off on its own.
            CoreUtilities.Logger.shared.error("[AppLock] Can't tell whether the device has a screen lock: \(method)")
            return nil
        }
        return availability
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
        } else {
            CoreUtilities.Logger.shared.info("[AppLock] The prompt ended with \(result): \(code)")
        }
        return result
    }

    // MARK: - Private Variables

    private let prompt = DeviceOwnerPrompt()

    // MARK: - Constants

    private enum Constants {
        static let success = 0
        /// No code of `BiometricPrompt`: the prompt couldn't be shown; the log says why.
        static let notShown = -1
    }
}
