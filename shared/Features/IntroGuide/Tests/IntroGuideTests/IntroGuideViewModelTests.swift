import Analytics
import XCTest
@testable import IntroGuide

/// The step `IntroGuideScreen` shows.
@MainActor
final class IntroGuideViewModelTests: XCTestCase {
    func testShowsTheConsentStepWhileItIsPending() {
        let sut = makeSUT()

        XCTAssertEqual(sut.currentStep, .analyticsConsent)
    }

    func testAnsweringTheLastStepLeavesNothingToShow() {
        let sut = makeSUT()

        sut.chooseAnalyticsConsent(shared: true)

        XCTAssertNil(sut.currentStep)
    }

    func testNothingToShowWhenEveryStepIsAnswered() {
        let sut = makeSUT(stored: "not_shared")

        XCTAssertNil(sut.currentStep)
    }
}

// MARK: - Private Methods

private extension IntroGuideViewModelTests {
    func makeSUT(stored: String? = nil) -> IntroGuideViewModel {
        let storage = InMemoryUserDefaultsStorage()
        if let stored {
            storage.values["analytics.consent"] = stored
        }
        let coordinator = IntroGuideCoordinator(analyticsConsent: .forTests(storage: storage))
        return IntroGuideViewModel(coordinator: coordinator)
    }
}
