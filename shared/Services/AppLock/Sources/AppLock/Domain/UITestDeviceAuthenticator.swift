#if DEBUG && os(iOS)
import AppLockApi
import Foundation

/// Stands in for Face ID in UI tests, selected with `--ui-app-lock <mode>`.
///
/// The simulator has no passcode, so the real authenticator would always report App lock as unavailable.
@MainActor
final class UITestDeviceAuthenticator: DeviceAuthenticating {
    enum Mode: String {
        case available
        case unavailable
        /// App lock is on at launch. The first prompt (the automatic one) is cancelled, so the lock
        /// screen stays up until the test taps Unlock.
        case locked
    }

    // MARK: - Constructors

    init(mode: Mode) {
        self.mode = mode
    }

    // MARK: - Public Methods

    func availability() -> AppLockAvailability? {
        mode == .unavailable ? .unavailable : .available(.faceID)
    }

    func authenticate(reason: String) async -> DeviceAuthenticationResult {
        switch mode {
        case .unavailable:
            return .unavailable
        case .locked where !hasCancelledFirstPrompt:
            hasCancelledFirstPrompt = true
            return .cancelled
        case .available, .locked:
            return .success
        }
    }

    // MARK: - Private Variables

    private let mode: Mode
    private var hasCancelledFirstPrompt = false
}
#endif
