import Analytics
@testable import AppLock
import AppLockApi
import Assets
import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class AppLockControllerTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() async throws {
        try await super.setUp()
        authenticator = FakeDeviceAuthenticator()
        storage = InMemoryUserDefaultsStorage()
        analytics = SpyAnalyticsService()
        clock = FakeClock()
    }

    // MARK: - Launch

    func testStartsUnlockedWhenOff() {
        let sut = makeSUT()

        sut.start()

        XCTAssertFalse(sut.isEnabled)
        XCTAssertEqual(sut.state, .unlocked)
    }

    func testColdLaunchLocksWhenOn() {
        storage.appLockEnabled = true
        let sut = makeSUT()

        sut.start()

        XCTAssertEqual(sut.state, .locked)
    }

    func testLaunchWithoutPasscodeTurnsAppLockOff() {
        storage.appLockEnabled = true
        authenticator.availabilityValue = .unavailable
        let sut = makeSUT()

        sut.start()

        XCTAssertEqual(sut.state, .unlocked)
        XCTAssertFalse(sut.isEnabled)
        XCTAssertFalse(storage.appLockEnabled)
    }

    func testUnknownAvailabilityAtLaunchKeepsAppLockOnAndLocked() {
        storage.appLockEnabled = true
        authenticator.availabilityValue = nil
        let sut = makeSUT()

        sut.start()

        XCTAssertEqual(sut.state, .locked)
        XCTAssertTrue(sut.isEnabled)
        XCTAssertTrue(storage.appLockEnabled)
    }

    func testUnknownAvailabilityLaterKeepsWhatWasKnown() {
        let sut = makeSUT()
        sut.start()
        authenticator.availabilityValue = nil

        sut.refreshAvailability()

        XCTAssertEqual(sut.availability, .available(.faceID))
    }

    /// The privacy cover must be up when the change returns, before iOS takes the app switcher snapshot.
    func testStateChangeHandlerRunsBeforeTheChangeReturns_OnlyForAChange() {
        storage.appLockEnabled = true
        let sut = makeSUT()
        var states: [AppLockState] = []
        sut.onStateChange = { states.append($0) }

        sut.start()
        XCTAssertEqual(states, [.locked])

        sut.sceneDidChange(to: .inactive)
        XCTAssertEqual(states, [.locked], "a locked app stays locked: no change to report")
    }

    func testFirstActivationPromptsOnceAndUnlocks() async {
        let sut = makeStartedLockedSUT()

        sut.sceneDidChange(to: .active)

        await waitUntil { sut.state == .unlocked }
        XCTAssertEqual(authenticator.reasons.count, 1)
    }

    func testCancelledPromptStaysLockedAndDoesNotPromptAgainByItself() async {
        authenticator.results = [.cancelled]
        let sut = makeStartedLockedSUT()

        sut.sceneDidChange(to: .active)
        await waitUntil { !sut.isAuthenticating && authenticator.reasons.count == 1 }
        // The prompt's dismissal makes the scene active again.
        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .active)
        // Let a (wrong) second automatic prompt start, if there were one.
        try? await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(sut.state, .locked)
        XCTAssertEqual(authenticator.reasons.count, 1)
    }

    func testUnlockButtonAsksAgainAfterACancel() async {
        authenticator.results = [.cancelled, .success]
        let sut = makeStartedLockedSUT()
        sut.sceneDidChange(to: .active)
        await waitUntil { !sut.isAuthenticating && authenticator.reasons.count == 1 }

        await sut.unlock()

        XCTAssertEqual(sut.state, .unlocked)
        XCTAssertEqual(authenticator.reasons, [Strings.AppLock.unlockReason, Strings.AppLock.unlockReason])
    }

    func testReturnFromTheBackgroundPromptsAgainAfterACancel() async {
        authenticator.results = [.cancelled, .success]
        let sut = makeStartedLockedSUT()
        sut.sceneDidChange(to: .active)
        await waitUntil { !sut.isAuthenticating && authenticator.reasons.count == 1 }

        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .background)
        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .active)

        await waitUntil { sut.state == .unlocked }
        XCTAssertEqual(authenticator.reasons.count, 2)
    }

    /// Android 9 and 10 ask for the PIN on a screen of its own, which sends the app to the background.
    func testCancellingAPromptThatLeavesTheAppDoesNotPromptAgainByItself() async {
        authenticator.promptMayLeaveApp = true
        authenticator.holdsPrompts = true
        authenticator.results = [.cancelled]
        let sut = makeStartedLockedSUT()
        sut.sceneDidChange(to: .active)
        await waitUntil { sut.isAuthenticating && authenticator.reasons.count == 1 }

        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .background)
        authenticator.finishPendingPrompt()
        await waitUntil { !sut.isAuthenticating }
        sut.sceneDidChange(to: .active)
        // Let a (wrong) second automatic prompt start, if there were one.
        try? await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(sut.state, .locked)
        XCTAssertEqual(authenticator.reasons.count, 1)
    }

    func testLeavingTheAppDuringAPromptOverItIsANewVisit() async {
        authenticator.holdsPrompts = true
        authenticator.results = [.cancelled, .success]
        let sut = makeStartedLockedSUT()
        sut.sceneDidChange(to: .active)
        await waitUntil { sut.isAuthenticating && authenticator.reasons.count == 1 }

        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .background)
        authenticator.finishPendingPrompt()
        await waitUntil { !sut.isAuthenticating }
        sut.sceneDidChange(to: .active)
        await waitUntil { authenticator.reasons.count == 2 && sut.isAuthenticating }
        authenticator.finishPendingPrompt()

        await waitUntil { sut.state == .unlocked }
        XCTAssertEqual(authenticator.reasons.count, 2)
    }

    func testFailedUnlockStaysLocked() async {
        let sut = makeStartedLockedSUT()
        authenticator.results = [.failed(code: Self.notInteractive)]

        await sut.unlock()

        XCTAssertEqual(sut.state, .locked)
        XCTAssertTrue(sut.isEnabled)
        XCTAssertFalse(sut.isAuthenticating)
    }

    func testFailedUnlockIsReportedToAnalytics() async {
        let sut = makeStartedLockedSUT()
        authenticator.results = [.failed(code: Self.notInteractive)]

        await sut.unlock()

        XCTAssertEqual(analytics.events.last?.name, "error_occurred")
        XCTAssertEqual(analytics.events.last?.parameters["error_type"], "AppLockAuthenticationError")
        XCTAssertEqual(
            analytics.recordedErrors.last as? AppLockAuthenticationError,
            AppLockAuthenticationError(stage: .unlock, code: Self.notInteractive)
        )
    }

    func testFailedToggleIsReportedToAnalytics() async {
        let sut = makeSUT()
        sut.start()
        authenticator.results = [.failed(code: Self.notInteractive)]

        _ = await sut.setEnabled(true, reason: "on")

        XCTAssertEqual(
            analytics.recordedErrors.last as? AppLockAuthenticationError,
            AppLockAuthenticationError(stage: .toggle, code: Self.notInteractive)
        )
    }

    func testCancelIsNotReportedAsAnError() async {
        let sut = makeStartedLockedSUT()
        authenticator.results = [.cancelled]

        await sut.unlock()

        XCTAssertTrue(analytics.recordedErrors.isEmpty)
        XCTAssertFalse(analytics.events.contains { $0.name == "error_occurred" })
    }

    func testUnlockIsIgnoredWhenNotLocked() async {
        let sut = makeSUT()
        sut.start()

        await sut.unlock()
        sut.sceneDidChange(to: .inactive)
        await sut.unlock()

        XCTAssertTrue(authenticator.reasons.isEmpty)
    }

    func testRemovedPasscodeWhileLockedTurnsAppLockOff() async {
        let sut = makeStartedLockedSUT()
        authenticator.availabilityValue = .unavailable
        authenticator.results = [.unavailable]

        await sut.unlock()

        XCTAssertEqual(sut.state, .unlocked)
        XCTAssertFalse(sut.isEnabled)
        XCTAssertFalse(storage.appLockEnabled)
    }

    // MARK: - Privacy cover

    func testInactiveShowsThePrivacyCoverAndActiveRemovesIt() async {
        let sut = await makeUnlockedEnabledSUT()

        sut.sceneDidChange(to: .inactive)
        XCTAssertEqual(sut.state, .privacyCovered)

        sut.sceneDidChange(to: .active)
        XCTAssertEqual(sut.state, .unlocked)
    }

    func testNoCoverWhenAppLockIsOff() {
        let sut = makeSUT()
        sut.start()

        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .background)

        XCTAssertEqual(sut.state, .unlocked)
    }

    func testOwnPromptDoesNotShowThePrivacyCover() async {
        let sut = await makeUnlockedEnabledSUT()
        authenticator.holdsPrompts = true

        let task = Task { await sut.toggleOff() }
        await waitUntil { sut.isAuthenticating }
        sut.sceneDidChange(to: .inactive)

        XCTAssertEqual(sut.state, .unlocked)
        authenticator.finishPendingPrompt()
        await task.value
    }

    // MARK: - Background delay

    func testImmediatelyLocksAfterAnyTripToTheBackground() async {
        let sut = await makeUnlockedEnabledSUT()

        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .background)
        XCTAssertEqual(sut.state, .privacyCovered)
        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .active)

        XCTAssertEqual(sut.state, .locked)
        await waitUntil { sut.state == .unlocked }
    }

    func testReturningBeforeTheDelayDoesNotLock() async {
        storage.appLockDelay = .oneMinute
        let sut = await makeUnlockedEnabledSUT()

        sut.sceneDidChange(to: .background)
        clock.now += 59
        sut.sceneDidChange(to: .active)

        XCTAssertEqual(sut.state, .unlocked)
        XCTAssertEqual(authenticator.reasons.count, 1)
    }

    func testReturningAfterTheDelayLocks() async {
        storage.appLockDelay = .fiveMinutes
        let sut = await makeUnlockedEnabledSUT()
        authenticator.results = [.cancelled]

        sut.sceneDidChange(to: .background)
        clock.now += 300
        sut.sceneDidChange(to: .active)

        XCTAssertEqual(sut.state, .locked)
    }

    func testTheDelayCountsFromTheFirstBackgroundOnly() async {
        storage.appLockDelay = .oneMinute
        let sut = await makeUnlockedEnabledSUT()
        authenticator.results = [.cancelled]

        sut.sceneDidChange(to: .background)
        clock.now += 40
        sut.sceneDidChange(to: .background)
        clock.now += 20
        sut.sceneDidChange(to: .active)

        XCTAssertEqual(sut.state, .locked)
    }

    // MARK: - Settings

    func testTurningOnNeedsAuthenticationAndIsStored() async {
        let sut = makeSUT()
        sut.start()

        let changed = await sut.setEnabled(true, reason: "on")

        XCTAssertTrue(changed)
        XCTAssertTrue(sut.isEnabled)
        XCTAssertTrue(storage.appLockEnabled)
        XCTAssertEqual(authenticator.reasons, ["on"])
        XCTAssertEqual(sut.state, .unlocked, "Turning it on doesn't lock the app that's in use")
        XCTAssertEqual(analytics.events.last?.name, "app_lock_changed")
        XCTAssertEqual(analytics.events.last?.parameters["enabled"], "true")
    }

    func testEnabledChangeHandlerRunsForEveryChangeOnly() async {
        let sut = makeSUT()
        var changes: [Bool] = []
        sut.onEnabledChange = { changes.append($0) }
        sut.start()

        _ = await sut.setEnabled(true, reason: "on")
        _ = await sut.setEnabled(true, reason: "on")
        XCTAssertEqual(changes, [true])

        authenticator.availabilityValue = .unavailable
        sut.refreshAvailability()
        XCTAssertEqual(changes, [true, false], "a removed passcode turns it off too")
    }

    func testCancelledAuthenticationKeepsTheSetting() async {
        let sut = makeSUT()
        sut.start()
        authenticator.results = [.cancelled]

        let changed = await sut.setEnabled(true, reason: "on")

        XCTAssertFalse(changed)
        XCTAssertFalse(sut.isEnabled)
        XCTAssertFalse(storage.appLockEnabled)
        XCTAssertTrue(analytics.events.isEmpty)
    }

    func testTurningOffNeedsAuthentication() async {
        let sut = await makeUnlockedEnabledSUT()
        authenticator.results = [.failed(code: Self.notInteractive)]

        let changed = await sut.setEnabled(false, reason: "off")

        XCTAssertFalse(changed)
        XCTAssertTrue(sut.isEnabled)
    }

    func testDelayIsStoredAndTracked() {
        let sut = makeSUT()
        sut.start()

        sut.setDelay(.fiveMinutes)

        XCTAssertEqual(sut.delay, .fiveMinutes)
        XCTAssertEqual(storage.appLockDelay, .fiveMinutes)
        XCTAssertEqual(analytics.events.last?.parameters["delay"], "five_minutes")
    }

    func testTurningOffIsTracked() async {
        let sut = await makeUnlockedEnabledSUT()

        let changed = await sut.setEnabled(false, reason: "off")

        XCTAssertTrue(changed)
        XCTAssertFalse(storage.appLockEnabled)
        XCTAssertEqual(analytics.events.last?.name, "app_lock_changed")
        XCTAssertEqual(analytics.events.last?.parameters["enabled"], "false")
    }

    func testSameDelayIsNotStoredOrTrackedAgain() {
        let sut = makeSUT()
        sut.start()

        sut.setDelay(.immediately)

        XCTAssertTrue(analytics.events.isEmpty)
        XCTAssertNil(storage.value(forKey: AppLockPreferenceKey.delay.rawValue) as String?)
    }

    func testDelayIsKeptAfterRestart() {
        let first = makeSUT()
        first.start()
        first.setDelay(.fiveMinutes)

        let second = makeSUT()
        second.start()

        XCTAssertEqual(second.delay, .fiveMinutes)
    }

    func testTurningOffWhenThePasscodeWasRemovedTurnsAppLockOff() async {
        let sut = await makeUnlockedEnabledSUT()
        authenticator.availabilityValue = .unavailable
        authenticator.results = [.unavailable]

        let changed = await sut.setEnabled(false, reason: "off")

        XCTAssertFalse(changed)
        XCTAssertFalse(sut.isEnabled)
        XCTAssertFalse(storage.appLockEnabled)
        XCTAssertEqual(sut.availability, .unavailable)
        XCTAssertEqual(sut.state, .unlocked)
    }

    /// Android 9 and 10: the app is active again, and locked, before the PIN screen's answer arrives.
    func testTurningOffWithAPromptThatLeavesTheAppLeavesItUnlocked() async {
        let sut = await makeUnlockedEnabledSUT()

        let changed = await setEnabledWithAPromptThatLeavesTheApp(sut, false, result: .success)

        XCTAssertTrue(changed)
        XCTAssertFalse(sut.isEnabled)
        XCTAssertEqual(sut.state, .unlocked)
    }

    func testCancellingToTurnOffWithAPromptThatLeavesTheAppStaysLocked() async {
        let sut = await makeUnlockedEnabledSUT()

        let changed = await setEnabledWithAPromptThatLeavesTheApp(sut, false, result: .cancelled)

        XCTAssertFalse(changed)
        XCTAssertTrue(sut.isEnabled)
        XCTAssertEqual(sut.state, .locked)
    }

    func testTurningOnWhenThePasscodeWasRemovedLeavesItOff() async {
        let sut = makeSUT()
        sut.start()
        authenticator.availabilityValue = .unavailable
        authenticator.results = [.unavailable]

        let changed = await sut.setEnabled(true, reason: "on")

        XCTAssertFalse(changed)
        XCTAssertFalse(sut.isEnabled)
        XCTAssertEqual(sut.availability, .unavailable)
        XCTAssertTrue(analytics.events.isEmpty)
    }

    func testSettingsValueMatchesTheController() async {
        storage.appLockDelay = .oneMinute
        let sut = await makeUnlockedEnabledSUT()

        XCTAssertEqual(
            sut.settings,
            AppLockSettings(isEnabled: true, delay: .oneMinute, availability: .available(.faceID))
        )
    }

    // MARK: - Private Variables

    /// `LAError.Code.notInteractive`: the prompt couldn't be shown.
    private static let notInteractive = -1004

    private var authenticator: FakeDeviceAuthenticator!
    private var storage: InMemoryUserDefaultsStorage!
    private var analytics: SpyAnalyticsService!
    private var clock: FakeClock!
}

// MARK: - Private Methods

private extension AppLockControllerTests {
    struct Deps: AppLockControllerDeps {
        let authenticator: any DeviceAuthenticating
        let storage: UserDefaultsStorageProtocol
        let analytics: any AnalyticsService
        let clock: any AppLockClock
    }

    func setEnabledWithAPromptThatLeavesTheApp(
        _ sut: AppLockController,
        _ isEnabled: Bool,
        result: DeviceAuthenticationResult
    ) async -> Bool {
        authenticator.promptMayLeaveApp = true
        authenticator.holdsPrompts = true
        authenticator.results = [result]
        let change = Task { await sut.setEnabled(isEnabled, reason: "change") }
        await waitUntil { sut.isAuthenticating }
        sut.sceneDidChange(to: .inactive)
        sut.sceneDidChange(to: .background)
        sut.sceneDidChange(to: .active)
        XCTAssertEqual(sut.state, .locked)
        authenticator.finishPendingPrompt()
        return await change.value
    }

    func makeSUT() -> AppLockController {
        AppLockController(deps: Deps(
            authenticator: authenticator,
            storage: storage,
            analytics: analytics,
            clock: clock
        ))
    }

    /// Cold launch with App lock on; the scene hasn't become active yet.
    func makeStartedLockedSUT() -> AppLockController {
        storage.appLockEnabled = true
        let sut = makeSUT()
        sut.start()
        return sut
    }

    /// App lock on, already unlocked by one successful prompt.
    func makeUnlockedEnabledSUT() async -> AppLockController {
        storage.appLockEnabled = true
        let sut = makeSUT()
        sut.start()
        sut.sceneDidChange(to: .active)
        await waitUntil { sut.state == .unlocked && !sut.isAuthenticating }
        return sut
    }
}

private extension AppLockController {
    /// Turning App lock off asks for authentication: a prompt the app itself started.
    func toggleOff() async {
        _ = await setEnabled(false, reason: "off")
    }
}
