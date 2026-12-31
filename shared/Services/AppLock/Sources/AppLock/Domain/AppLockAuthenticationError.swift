import Foundation

/// A biometric or passcode check that failed for a technical reason.
///
/// A cancel or a missing passcode is not one. The error is reported to analytics so real devices show
/// how often it happens. The user sees nothing: the toggle snaps back, or the lock screen stays.
struct AppLockAuthenticationError: CustomNSError, Equatable {
    enum Stage: String {
        case unlock
        case toggle
    }

    // MARK: - Public Variables

    static let errorDomain = "AppLock.Authentication"

    let stage: Stage
    /// The system's error code: `LAError.Code` on iOS, `BiometricPrompt`'s on Android.
    let code: Int

    var errorCode: Int { code }

    var errorUserInfo: [String: Any] {
        [Constants.stageKey: stage.rawValue]
    }

    // MARK: - Constants

    private enum Constants {
        static let stageKey = "stage"
    }
}
