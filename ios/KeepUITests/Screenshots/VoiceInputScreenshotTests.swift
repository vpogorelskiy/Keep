import CoreUI
import XCTest

/// Voice sheet and the sheet it leads to. States match the Penpot row "Voice Input".
final class VoiceInputScreenshotTests: BaseScreenshotTest {
    func test_listening() {
        openPreset("listening", waitingFor: UITestIdentifiers.VoiceInput.doneButton)
        capture("Listening")
    }

    func test_understanding() {
        openPreset("understanding", waitingFor: UITestIdentifiers.VoiceInput.understanding)
        capture("Understanding")
    }

    func test_didntCatchThat() {
        openPreset("noSpeech", waitingFor: UITestIdentifiers.VoiceInput.noSpeechCard)
        capture("Didn't Catch That")
    }

    func test_cantRun() {
        openPreset("cantRun", waitingFor: UITestIdentifiers.VoiceInput.unavailableCard)
        capture("Can't Run")
    }

    func test_permissionDenied() {
        openPreset("permissionDenied", waitingFor: UITestIdentifiers.VoiceInput.openSettingsButton)
        capture("Permission Denied")
    }

    func test_fromVoice() {
        launch(fixture: Constants.fixture, extraArguments: [
            AppLaunchArguments.voiceTranscript, Constants.fromVoiceTranscript,
            AppLaunchArguments.voiceHoldOutlines
        ])
        holdAdd()
        tapElement(UITestIdentifiers.VoiceInput.doneButton)
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 5)
        capture("From Voice")
    }
}

// MARK: - Private Methods

private extension VoiceInputScreenshotTests {
    func openPreset(
        _ preset: String,
        waitingFor identifier: String
    ) {
        launch(fixture: Constants.fixture, extraArguments: [
            AppLaunchArguments.voiceTranscript, Constants.transcript,
            AppLaunchArguments.voicePreset, preset
        ])
        holdAdd()
        _ = waitFor(identifier)
        // The sheet is on screen before its presentation animation has finished.
        sleep(1)
    }

    func holdAdd() {
        waitFor(UITestIdentifiers.TabBar.addHitArea, timeout: 15).press(forDuration: Constants.holdDuration)
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "demo"
    static let transcript = "Coffee at Blue Bottle, four fifty, card ending forty-five twenty-one"
    static let fromVoiceTranscript = "Food 4.50"
    static let holdDuration: TimeInterval = 0.8
}
