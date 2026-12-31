import Foundation
@testable import SpeechInput
import TestSupport
import VoiceInputApi
import XCTest

@MainActor
final class AndroidSpeechRecognizerTests: XCTestCase {
    // MARK: - Permission

    func testAuthorization_microphoneAllowed_isAuthorized() {
        XCTAssertEqual(sut.authorization, .authorized)
    }

    func testAuthorization_microphoneNotAllowed_asksFirst() {
        service.isMicrophoneAllowed = false

        XCTAssertEqual(sut.authorization, .notDetermined)
    }

    func testRequestAuthorization_returnsTheAnswer() async {
        let refused = await sut.requestAuthorization()
        service.isMicrophoneGrantedOnRequest = true
        let granted = await sut.requestAuthorization()

        XCTAssertEqual(refused, .denied)
        XCTAssertEqual(granted, .authorized)
    }

    // MARK: - Starting

    func testStart_noEngine_throwsRecognizerUnavailable() async {
        service.engines = []

        do {
            _ = try await sut.start(locale: Locale(identifier: "en_US"))
            XCTFail("Started without an engine")
        } catch {
            XCTAssertEqual(error as? SpeechFailure, .recognizerUnavailable)
        }
        XCTAssertTrue(service.startedEngines.isEmpty)
    }

    func testStart_passesLanguageTagAndPreferredEngine() async throws {
        service.engines = [.onDevice, .systemService]

        _ = try await sut.start(locale: Locale(identifier: "pt_BR"))

        XCTAssertEqual(service.languageTags, ["pt-BR"])
        XCTAssertEqual(service.startedEngines, [.onDevice])
    }

    // MARK: - Recording

    func testPartialTexts_replaceEachOther() async throws {
        let events = try await record()

        service.send(.partial("Coffee"))
        service.send(.partial("Coffee 5"))
        // Some services send an empty text between words.
        service.send(.partial(""))
        sut.cancel()

        let received = await collect(events)
        XCTAssertEqual(received, [.transcript("Coffee"), .transcript("Coffee 5")])
    }

    func testPause_startsNextSession_andJoinsTexts() async throws {
        let events = try await record()

        service.send(.partial("Coffee"))
        service.send(.result("Coffee and cake"))
        service.send(.partial("5 euro"))
        sut.cancel()

        let received = await collect(events)
        XCTAssertEqual(service.startedEngines.count, 2)
        XCTAssertEqual(received.last, .transcript("Coffee and cake 5 euro"))
    }

    func testSilentSession_startsNextOne_withoutFailing() async throws {
        let events = try await record()

        service.send(.failed(.nothingRecognized))
        sut.cancel()

        let received = await collect(events)
        XCTAssertEqual(service.startedEngines.count, 2)
        XCTAssertEqual(received, [])
    }

    func testLoudness_becomesLevelBetween0And1() async throws {
        let events = try await record()

        service.send(.loudness(-2))
        service.send(.loudness(10))
        sut.cancel()

        let levels = await collect(events).compactMap { event -> Float? in
            guard case .level(let level) = event else { return nil }
            return level
        }
        XCTAssertEqual(levels.count, 2)
        XCTAssertEqual(levels.first, 0)
        XCTAssertGreaterThan(levels.last ?? 0, 0)
        XCTAssertLessThanOrEqual(levels.last ?? 0, 1)
    }

    func testEventOfAnEarlierSession_isIgnored() async throws {
        let events = try await record()
        service.send(.result("Coffee"))

        service.send(.partial("late"), fromSession: 0)
        sut.cancel()

        let received = await collect(events)
        XCTAssertEqual(received, [.transcript("Coffee")])
    }

    // MARK: - Finishing

    func testFinish_waitsForFinalText() async throws {
        _ = try await record()
        service.send(.result("Coffee"))
        service.send(.partial("4"))
        service.eventOnStop = .result("4.50")

        let text = await sut.finish()

        XCTAssertEqual(text, "Coffee 4.50")
        XCTAssertEqual(service.stopCount, 1)
        XCTAssertEqual(service.cancelCount, 1)
        XCTAssertEqual(service.startedEngines.count, 2)
    }

    func testFinish_errorInsteadOfFinalText_keepsPartialText() async throws {
        _ = try await record()
        service.send(.partial("Coffee 5"))
        service.eventOnStop = .failed(.nothingRecognized)

        let text = await sut.finish()

        XCTAssertEqual(text, "Coffee 5")
    }

    func testFinish_serviceNeverAnswers_usesPartialText() async throws {
        _ = try await record()
        service.send(.partial("Coffee 5"))

        let text = await sut.finish()

        XCTAssertEqual(text, "Coffee 5")
    }

    func testFinish_nothingSaid_returnsEmptyText() async throws {
        _ = try await record()
        service.eventOnStop = .failed(.nothingRecognized)

        let text = await sut.finish()

        XCTAssertEqual(text, "")
    }

    func testFinish_endsTheStream() async throws {
        let events = try await record()
        service.eventOnStop = .result("")

        _ = await sut.finish()

        let received = await collect(events)
        XCTAssertEqual(received, [])
    }

    func testCancelWhileFinishing_returnsNothing() async throws {
        let sut = AndroidSpeechRecognizer(service: service, timing: .init(answer: .seconds(60), finalResult: .seconds(60), busyRetry: .zero))
        _ = try await sut.start(locale: Locale(identifier: "en_US"))
        service.send(.partial("Coffee"))
        let finishing = Task { await sut.finish() }
        await waitUntil { self.service.stopCount == 1 }

        sut.cancel()

        let text = await finishing.value
        XCTAssertEqual(text, "")
    }

    func testStartAgain_forgetsEarlierText() async throws {
        _ = try await record()
        service.send(.result("Coffee"))
        sut.cancel()

        _ = try await record()
        service.eventOnStop = .result("Tea")
        let text = await sut.finish()

        XCTAssertEqual(text, "Tea")
    }

    // MARK: - Cancelling

    func testCancel_letsGoOfTheService_andIgnoresWhatFollows() async throws {
        let events = try await record()

        sut.cancel()
        service.send(.result("late"))

        let received = await collect(events)
        XCTAssertEqual(service.cancelCount, 1)
        XCTAssertEqual(service.startedEngines.count, 1)
        XCTAssertEqual(received, [])
    }

    func testCancel_neverStarted_leavesServiceAlone() {
        sut.cancel()

        XCTAssertEqual(service.cancelCount, 0)
    }

    // MARK: - Failing

    func testErrors_reportTheirFailure() async throws {
        let failures: [(SpeechServiceError, SpeechFailure)] = [
            (.languageUnavailable, .recognizerUnavailable),
            (.network, .recognizerUnavailable),
            (.microphone, .audio),
            (.other(code: 5), .recognition)
        ]
        for (error, failure) in failures {
            let events = try await record()

            service.send(.failed(error))
            sut.cancel()

            let received = await collect(events)
            XCTAssertEqual(received, [.failed(failure)], "\(error)")
        }
    }

    func testStartThrows_reportsFailure() async throws {
        service.startError = .other(code: -1)

        let events = try await record()
        sut.cancel()

        let received = await collect(events)
        XCTAssertEqual(received, [.failed(.recognition)])
    }

    func testOnDeviceEngineWithoutLanguage_fallsBackToSystemService() async throws {
        service.engines = [.onDevice, .systemService]
        let events = try await record()

        service.send(.failed(.languageUnavailable))
        service.send(.partial("Kafa"))
        sut.cancel()

        let received = await collect(events)
        XCTAssertEqual(service.startedEngines, [.onDevice, .systemService])
        XCTAssertEqual(received, [.transcript("Kafa")])
    }

    /// Android doesn't report an on-device engine that is there but disabled.
    func testOnDeviceEngineNeverAnswers_fallsBackToSystemService() async throws {
        service.engines = [.onDevice, .systemService]
        let sut = impatientSUT()

        _ = try await sut.start(locale: Locale(identifier: "en_US"))

        await waitUntil { self.service.startedEngines == [.onDevice, .systemService] }
        sut.cancel()
    }

    func testNoEngineAnswers_failsAsUnavailable() async throws {
        let sut = impatientSUT()

        let events = try await sut.start(locale: Locale(identifier: "en_US"))

        let failure = await events.first { _ in true }
        XCTAssertEqual(failure, .failed(.recognizerUnavailable))
    }

    func testEngineThatIsReady_mayStaySilent() async throws {
        let sut = impatientSUT()
        let events = try await sut.start(locale: Locale(identifier: "en_US"))

        service.send(.ready)
        // Nothing to wait for: give the timeout time to run out, then check it changed nothing.
        try await Task.sleep(for: .milliseconds(60))
        sut.cancel()

        let received = await collect(events)
        XCTAssertEqual(received, [])
    }

    func testBusyEngine_isAskedAgain() async throws {
        _ = try await record()

        service.send(.failed(.busy))

        await waitUntil { self.service.startedEngines.count == 2 }
    }

    func testEngineThatStaysBusy_failsInTheEnd() async throws {
        service.immediateEvent = .failed(.busy)

        let events = try await record()

        let failure = await events.first { _ in true }
        XCTAssertEqual(failure, .failed(.audio))
        XCTAssertEqual(service.startedEngines.count, 6)
    }

    func testEngineThatNeverHears_failsInTheEnd() async throws {
        service.immediateEvent = .failed(.nothingRecognized)

        let events = try await record()

        let failure = await events.first { _ in true }
        XCTAssertEqual(failure, .failed(.recognition))
        XCTAssertEqual(service.startedEngines.count, 30)
    }

    func testFinishWhileWaitingForABusyEngine_returnsWhatWasHeard() async throws {
        _ = try await record()
        service.send(.result("Coffee 5"))
        service.send(.failed(.busy))

        let text = await sut.finish()

        XCTAssertEqual(text, "Coffee 5")
        XCTAssertEqual(service.stopCount, 0)
    }

    // MARK: - Error codes

    /// The values of `SpeechRecognizer.ERROR_…`.
    func testErrorCodes() {
        let meanings: [Int: SpeechServiceError] = [
            1: .network, 2: .network, 3: .microphone, 4: .network, 5: .other(code: 5), 6: .nothingRecognized,
            7: .nothingRecognized, 8: .busy, 9: .microphone, 10: .other(code: 10), 11: .other(code: 11),
            12: .languageUnavailable, 13: .languageUnavailable
        ]
        for (code, meaning) in meanings {
            XCTAssertEqual(SpeechServiceError(code: code), meaning, "\(code)")
        }
    }

    // MARK: - Private Variables

    private let service = FakeSpeechService()
    private lazy var sut = AndroidSpeechRecognizer(
        service: service,
        timing: .init(answer: .seconds(60), finalResult: .milliseconds(20), busyRetry: .milliseconds(1))
    )
}

// MARK: - Private Methods

private extension AndroidSpeechRecognizerTests {
    func record() async throws -> AsyncStream<SpeechEvent> {
        try await sut.start(locale: Locale(identifier: "en_US"))
    }

    /// Gives an engine next to no time to answer.
    func impatientSUT() -> AndroidSpeechRecognizer {
        AndroidSpeechRecognizer(
            service: service,
            timing: .init(answer: .milliseconds(10), finalResult: .milliseconds(20), busyRetry: .milliseconds(1))
        )
    }

    /// Everything the stream sent; the recording must be over.
    func collect(_ events: AsyncStream<SpeechEvent>) async -> [SpeechEvent] {
        var received: [SpeechEvent] = []
        for await event in events {
            received.append(event)
        }
        return received
    }
}
