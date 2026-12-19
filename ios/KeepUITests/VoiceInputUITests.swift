import CoreUI
import XCTest

/// Voice sheet opened by holding "+", with speech recognition and parsing scripted
/// (`AppLaunchArguments.voiceTranscript`).
final class VoiceInputUITests: BaseUITest {
    func test_tap_opensEmptyAddTransaction() {
        launchVoice(transcript: Constants.spoken)

        tapAddTab()

        XCTAssertTrue(element(UITestIdentifiers.Transactions.fromAmount).waitForExistence(timeout: 5))
        XCTAssertFalse(element(UITestIdentifiers.VoiceInput.sheet).exists)
    }

    func test_hold_opensVoiceSheetRecording() {
        launchVoice(transcript: Constants.spoken)

        holdAdd()

        _ = waitFor(UITestIdentifiers.VoiceInput.doneButton)
        _ = waitFor(UITestIdentifiers.VoiceInput.cancelButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.VoiceInput.transcript).label.contains(Constants.spoken))
    }

    func test_done_opensPrefilledSheet() {
        launchVoice(transcript: Constants.spoken)
        holdAdd()

        tapElement(UITestIdentifiers.VoiceInput.doneButton)

        let amount = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 5)
        XCTAssertTrue(amount.label.contains("4.50"), "Amount was \(amount.label)")
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.noteRow).label.contains(Constants.spoken))
        XCTAssertTrue(app.staticTexts[Constants.category].exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.VoiceInput.sheet))
    }

    func test_cancel_closesWithoutSheet() {
        launchVoice(transcript: Constants.spoken)
        holdAdd()

        tapElement(UITestIdentifiers.VoiceInput.cancelButton)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.VoiceInput.sheet))
        XCTAssertFalse(element(UITestIdentifiers.Transactions.fromAmount).exists)
    }

    func test_swipeDown_closesWithoutSheet() {
        launchVoice(transcript: Constants.spoken)
        holdAdd()

        waitFor(UITestIdentifiers.VoiceInput.sheet).swipeDown(velocity: .fast)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.VoiceInput.sheet))
        XCTAssertFalse(element(UITestIdentifiers.Transactions.fromAmount).exists)
    }

    func test_tapOutside_closesWithoutSheet() {
        launchVoice(transcript: Constants.spoken)
        holdAdd()
        _ = waitFor(UITestIdentifiers.VoiceInput.doneButton)

        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.VoiceInput.sheet))
        XCTAssertFalse(element(UITestIdentifiers.Transactions.fromAmount).exists)
    }

    func test_silence_showsDidntCatchThat_tryAgainRecords() {
        launchVoice(transcript: "")
        holdAdd()

        tapElement(UITestIdentifiers.VoiceInput.doneButton)

        _ = waitFor(UITestIdentifiers.VoiceInput.noSpeechCard)
        tapElement(UITestIdentifiers.VoiceInput.tryAgainButton)
        _ = waitFor(UITestIdentifiers.VoiceInput.doneButton)
    }

    func test_silence_cancelCloses() {
        launchVoice(transcript: "")
        holdAdd()
        tapElement(UITestIdentifiers.VoiceInput.doneButton)
        _ = waitFor(UITestIdentifiers.VoiceInput.noSpeechCard)

        tapElement(UITestIdentifiers.VoiceInput.cancelButton)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.VoiceInput.sheet))
    }

    func test_recognitionUnavailable_showsReason() {
        launchVoice(transcript: Constants.spoken, extraArguments: [AppLaunchArguments.voiceUnavailable])

        holdAdd()

        _ = waitFor(UITestIdentifiers.VoiceInput.unavailableCard)
        _ = waitFor(UITestIdentifiers.VoiceInput.tryAgainButton)
        tapElement(UITestIdentifiers.VoiceInput.cancelButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.VoiceInput.sheet))
    }
}

// MARK: - Private Methods

private extension VoiceInputUITests {
    func launchVoice(
        transcript: String,
        extraArguments: [String] = []
    ) {
        app.terminate()
        app.launchArguments = Self.defaultLaunchArguments
            + [AppLaunchArguments.uiFixture, Constants.fixture]
            + [AppLaunchArguments.voiceTranscript, transcript]
            + extraArguments
        app.launch()
        _ = waitFor(UITestIdentifiers.TabBar.addHitArea, timeout: 15)
    }

    func holdAdd() {
        waitFor(UITestIdentifiers.TabBar.addHitArea).press(forDuration: Constants.holdDuration)
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "demo"
    static let spoken = "Food 4.50"
    static let category = "Food"
    static let holdDuration: TimeInterval = 0.8
}
