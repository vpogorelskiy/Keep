#if canImport(SkipFuse)
import SkipFuse
#endif
import Analytics
import AppLockApi
import Assets
import CoreUtilities
import Foundation
import Observation

/// What App lock currently hides.
public enum AppLockState: Equatable, Sendable {
    case unlocked
    case locked
    /// The privacy cover: the app is inactive or in the background (app switcher snapshot).
    case privacyCovered
}

/// The scene's phase, as App lock needs it (SwiftUI's `ScenePhase` without the SwiftUI import).
public enum AppLockScenePhase: Sendable {
    case active
    case inactive
    case background
}

@MainActor
public protocol AppLockControllerDeps {
    var authenticator: any DeviceAuthenticating { get }
    var storage: UserDefaultsStorageProtocol { get }
    var analytics: any AnalyticsService { get }
    var clock: any AppLockClock { get }
}

/// Owns App lock: the stored option, the lock state and its transitions (ADR 0035).
///
/// - Cold launch with App lock on: locked (`start()`).
/// - Inactive (app switcher, Control Center): privacy cover, unless our own prompt caused it.
/// - Back from the background after `delay` or longer: locked, and Face ID starts once by itself.
///   Earlier than that, the cover just goes away.
@MainActor
@Observable
public final class AppLockController {
    public typealias Deps = AppLockControllerDeps

    // MARK: - Public Variables

    public private(set) var state: AppLockState = .unlocked {
        didSet {
            guard state != oldValue else { return }
            Logger.shared.info("[AppLock] \(oldValue) → \(state)")
            onStateChange?(state)
        }
    }
    public private(set) var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            onEnabledChange?(isEnabled)
        }
    }
    public private(set) var delay: AppLockDelay = .immediately
    public private(set) var availability: AppLockAvailability = .unavailable
    /// A system authentication prompt is on screen (it makes the app inactive).
    public private(set) var isAuthenticating = false
    /// Called synchronously after every state change, before the setter returns: the privacy cover
    /// must be up before the app switcher snapshot takes one. The platform's lock window sets it.
    @ObservationIgnored public var onStateChange: ((AppLockState) -> Void)?
    /// Called synchronously after App lock was turned on or off, before the setter returns.
    @ObservationIgnored public var onEnabledChange: ((Bool) -> Void)?

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Reads the stored option and locks if it's on. Runs before the first frame (iOS:
    /// `AppLaunchTasks.runBeforeFirstFrame()`, Android: `KeepAppLock.start` in `onCreate`), so the app's content never shows unlocked.
    public func start() {
        guard !hasStarted else { return }
        hasStarted = true
        isEnabled = deps.storage.appLockEnabled
        delay = deps.storage.appLockDelay
        refreshAvailability()
        Logger.shared.info("[AppLock] Start: enabled \(isEnabled), delay \(delay.rawValue), \(availability)")
        if isEnabled {
            lock()
        }
    }

    public func sceneDidChange(to phase: AppLockScenePhase) {
        guard isEnabled else {
            state = .unlocked
            policy.reset()
            return
        }
        switch phase {
        case .inactive:
            if state == .unlocked && !isAuthenticating {
                state = .privacyCovered
            }
        case .background:
            policy.didEnterBackground(at: deps.clock.now)
            // Coming back is a new visit: Face ID may start by itself again, even after a cancel. Not when our own
            // prompt covers the app: cancelling it would start the next one, forever.
            if !(isAuthenticating && deps.authenticator.promptMayLeaveApp) {
                hasPromptedSinceLock = false
            }
            if state == .unlocked {
                state = .privacyCovered
            }
        case .active:
            becameActive()
        }
    }

    /// Asks for Face ID, Touch ID or the passcode and unlocks on success. The lock screen's button.
    public func unlock() async {
        guard state == .locked, !isAuthenticating else { return }
        let result = await authenticate(reason: Strings.AppLock.unlockReason)
        Logger.shared.info("[AppLock] Unlock prompt: \(result)")
        guard state == .locked else { return }
        switch result {
        case .success:
            state = .unlocked
            policy.reset()
        case .unavailable:
            // The passcode was removed: nothing can protect the app any more, so App lock turns off.
            Logger.shared.info("[AppLock] Device passcode removed; turning App lock off")
            refreshAvailability()
        case .failed(let code):
            reportFailure(.unlock, code: code)
        case .cancelled:
            break
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var policy = AppLockPolicy()
    private var hasStarted = false
    /// Face ID starts by itself once per lock and per return from the background; after a cancel only
    /// the button asks again.
    private var hasPromptedSinceLock = false
}

// MARK: - AppLockSettingsManaging

extension AppLockController: AppLockSettingsManaging {
    public var settings: AppLockSettings {
        AppLockSettings(isEnabled: isEnabled, delay: delay, availability: availability)
    }

    public func refreshAvailability() {
        guard let current = deps.authenticator.availability() else {
            // Unknown is not "no passcode": keep the setting and the lock as they are.
            Logger.shared.info("[AppLock] Availability unknown; keeping \(availability)")
            return
        }
        availability = current
        if availability == .unavailable && isEnabled {
            Logger.shared.error("[AppLock] The device has no passcode any more; turning App lock off")
            turnOff()
        }
    }

    public func setEnabled(_ isEnabled: Bool, reason: String) async -> Bool {
        guard isEnabled != self.isEnabled else { return true }
        let result = await authenticate(reason: reason)
        guard result == .success else {
            switch result {
            case .unavailable:
                refreshAvailability()
            case .failed(let code):
                reportFailure(.toggle, code: code)
            case .success, .cancelled:
                break
            }
            return false
        }
        if isEnabled {
            setStoredEnabled(true)
        } else {
            turnOff()
        }
        deps.analytics.track(.appLockChanged(enabled: isEnabled, delay: delay.rawValue))
        return true
    }

    public func setDelay(_ delay: AppLockDelay) {
        guard delay != self.delay else { return }
        self.delay = delay
        deps.storage.appLockDelay = delay
        deps.analytics.track(.appLockChanged(enabled: isEnabled, delay: delay.rawValue))
    }
}

// MARK: - Private Methods

private extension AppLockController {
    /// Nothing stays locked without App lock. The app can be: a prompt that leaves it locks it on the way back.
    func turnOff() {
        setStoredEnabled(false)
        state = .unlocked
        policy.reset()
    }

    func becameActive() {
        if state != .locked && policy.shouldLock(at: deps.clock.now, delay: delay) {
            lock()
        }
        policy.reset()
        switch state {
        case .locked:
            promptOnceSinceLock()
        case .privacyCovered:
            state = .unlocked
        case .unlocked:
            break
        }
    }

    func lock() {
        state = .locked
        hasPromptedSinceLock = false
    }

    func promptOnceSinceLock() {
        guard !hasPromptedSinceLock, !isAuthenticating else { return }
        hasPromptedSinceLock = true
        Task { await unlock() }
    }

    func authenticate(reason: String) async -> DeviceAuthenticationResult {
        isAuthenticating = true
        defer { isAuthenticating = false }
        return await deps.authenticator.authenticate(reason: reason)
    }

    /// Nothing is shown to the user (see `AppLockAuthenticationError`); this only counts it.
    func reportFailure(_ stage: AppLockAuthenticationError.Stage, code: Int) {
        deps.analytics.trackError(layer: .domain, error: AppLockAuthenticationError(stage: stage, code: code))
    }

    func setStoredEnabled(_ isEnabled: Bool) {
        self.isEnabled = isEnabled
        deps.storage.appLockEnabled = isEnabled
    }
}
