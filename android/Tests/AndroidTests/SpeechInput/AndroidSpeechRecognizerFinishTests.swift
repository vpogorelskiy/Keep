import Foundation
@testable import SpeechInput
import TestSupport
import VoiceInputApi
import XCTest

/// What `finish()` returns or throws once the user is done speaking.
@MainActor
final class AndroidSpeechRecognizerFinishTests: XCTestCase {
    // MARK: - Waiting for the final text

    func testFinish_waitsForFinalText() async throws {
        _ = try await record()
        service.send(.result("Coffee"))
        service.send(.partial("4"))
        service.eventOnStop = .result("4.50")

        let text = try await sut.finish()

        XCTAssertEqual(text, "Coffee 4.50")
        XCTAssertEqual(service.stopCount, 1)
        XCTAssertEqual(service.cancelCount, 1)
        XCTAssertEqual(service.startedEngines.count, 2)
    }

    func testFinish_errorInsteadOfFinalText_keepsPartialText() async throws {
        _ = try await record()
        service.send(.partial("Coffee 5"))
        service.eventOnStop = .failed(.nothingRecognized)

        let text = try await sut.finish()

        XCTAssertEqual(text, "Coffee 5")
    }

    func testFinish_serviceNeverAnswers_usesPartialText() async throws {
        _ = try await record()
        service.send(.partial("Coffee 5"))

        let text = try await sut.finish()

        XCTAssertEqual(text, "Coffee 5")
    }

    func testFinish_nothingSaid_returnsEmptyText() async throws {
        _ = try await record()
        service.eventOnStop = .failed(.nothingRecognized)

        let text = try await sut.finish()

        XCTAssertEqual(text, "")
    }

    func testFinish_endsTheStream() async throws {
        let events = try await record()
        service.eventOnStop = .result("")

        _ = try await sut.finish()

        let received = await collect(events)
        XCTAssertEqual(received, [])
    }

    func testFinish_finalTextArrivesLater_isWaitedFor() async throws {
        let sut = patientSUT()
        _ = try await sut.start(locale: Locale(identifier: "en_US"))
        service.send(.partial("Coffee"))
        let finishing = Task { try await sut.finish() }
        await waitUntil { self.service.stopCount == 1 }

        service.send(.result("Coffee 5"))

        let text = try await finishing.value
        XCTAssertEqual(text, "Coffee 5")
    }

    func testFinish_errorArrivesLater_endsTheWait() async throws {
        let sut = patientSUT()
        _ = try await sut.start(locale: Locale(identifier: "en_US"))
        service.send(.partial("Coffee"))
        let finishing = Task { try await sut.finish() }
        await waitUntil { self.service.stopCount == 1 }

        service.send(.failed(.nothingRecognized))

        let text = try await finishing.value
        XCTAssertEqual(text, "Coffee")
    }

    func testFinish_failsWithNothingHeard_throwsTheFailure() async throws {
        let failures: [(SpeechServiceError, SpeechFailure)] = [
            (.network, .recognizerUnavailable),
            (.languageUnavailable, .recognizerUnavailable),
            (.microphone, .audio),
            (.other(code: 5), .recognition)
        ]
        for (error, failure) in failures {
            _ = try await record()
            service.eventOnStop = .failed(error)

            do {
                let text = try await sut.finish()
                XCTFail("\(error) returned \"\(text)\"")
            } catch {
                XCTAssertEqual(error as? SpeechFailure, failure)
            }
        }
    }

    func testFinish_failsAfterWords_keepsThem() async throws {
        _ = try await record()
        service.send(.partial("Coffee 5"))
        service.eventOnStop = .failed(.network)

        let text = try await sut.finish()

        XCTAssertEqual(text, "Coffee 5")
    }

    func testFinishAfterAFailedOne_startsClean() async throws {
        _ = try await record()
        service.eventOnStop = .failed(.network)
        _ = try? await sut.finish()

        _ = try await record()
        service.eventOnStop = .failed(.nothingRecognized)
        let text = try await sut.finish()

        XCTAssertEqual(text, "")
    }

    func testCancelWhileFinishing_returnsNothing() async throws {
        let sut = patientSUT()
        _ = try await sut.start(locale: Locale(identifier: "en_US"))
        service.send(.partial("Coffee"))
        let finishing = Task { try await sut.finish() }
        await waitUntil { self.service.stopCount == 1 }

        sut.cancel()

        let text = try await finishing.value
        XCTAssertEqual(text, "")
    }

    func testFinishWhileWaitingForABusyEngine_returnsWhatWasHeard() async throws {
        _ = try await record()
        service.send(.result("Coffee 5"))
        service.send(.failed(.busy))

        let text = try await sut.finish()

        XCTAssertEqual(text, "Coffee 5")
        XCTAssertEqual(service.stopCount, 0)
    }

    func testFinishWhileWaitingForABusyEngine_nothingHeard_throwsAudio() async throws {
        _ = try await record()
        service.send(.failed(.busy))

        do {
            _ = try await sut.finish()
            XCTFail("Finished without a failure")
        } catch {
            XCTAssertEqual(error as? SpeechFailure, .audio)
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

private extension AndroidSpeechRecognizerFinishTests {
    func record() async throws -> AsyncStream<SpeechEvent> {
        try await sut.start(locale: Locale(identifier: "en_US"))
    }

    /// Runs into no time limit during a test.
    func patientSUT() -> AndroidSpeechRecognizer {
        AndroidSpeechRecognizer(
            service: service,
            timing: .init(answer: .seconds(60), finalResult: .seconds(60), busyRetry: .zero)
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
