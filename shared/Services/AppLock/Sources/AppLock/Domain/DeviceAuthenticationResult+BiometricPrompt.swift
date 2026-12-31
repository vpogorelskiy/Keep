public extension DeviceAuthenticationResult {
    /// The outcome of a prompt of Android's `BiometricPrompt` that ended with an error.
    ///
    /// Here and not in the Android app, so that its tests run on both platforms.
    ///
    /// - Parameter code: One of `BiometricPrompt.ERROR_…`.
    init(biometricPromptError code: Int) {
        switch BiometricPromptError(rawValue: code) {
        case .cancelled, .userCancelled, .timedOut, .negativeButton:
            self = .cancelled
        case .noDeviceCredential:
            self = .unavailable
        case nil:
            self = .failed(code: code)
        }
    }
}

/// The errors of `BiometricPrompt` that aren't technical failures.
private enum BiometricPromptError: Int {
    /// Nobody answered the prompt.
    case timedOut = 3
    /// The system took the prompt away, for example when the app was left.
    case cancelled = 5
    case userCancelled = 10
    case negativeButton = 13
    /// The device has no PIN, pattern or password.
    case noDeviceCredential = 14
}
