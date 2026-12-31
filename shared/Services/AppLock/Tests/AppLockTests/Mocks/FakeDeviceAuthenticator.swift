@testable import AppLock
import AppLockApi

/// Answers prompts from a queue; an empty queue answers `defaultResult`. Can hold a prompt open
/// until `finishPendingPrompt()` to test what happens while it's on screen.
@MainActor
final class FakeDeviceAuthenticator: DeviceAuthenticating {
    // MARK: - Public Variables

    /// `nil`: LocalAuthentication couldn't tell.
    var availabilityValue: AppLockAvailability? = .available(.faceID)
    var results: [DeviceAuthenticationResult] = []
    var defaultResult: DeviceAuthenticationResult = .success
    var holdsPrompts = false
    var promptMayLeaveApp = false
    private(set) var reasons: [String] = []

    // MARK: - Public Methods

    func availability() -> AppLockAvailability? {
        availabilityValue
    }

    func authenticate(reason: String) async -> DeviceAuthenticationResult {
        reasons.append(reason)
        let result = results.isEmpty ? defaultResult : results.removeFirst()
        guard holdsPrompts else { return result }
        return await withCheckedContinuation { continuation in
            pending = { continuation.resume(returning: result) }
        }
    }

    func finishPendingPrompt() {
        let finish = pending
        pending = nil
        finish?()
    }

    // MARK: - Private Variables

    private var pending: (() -> Void)?
}
