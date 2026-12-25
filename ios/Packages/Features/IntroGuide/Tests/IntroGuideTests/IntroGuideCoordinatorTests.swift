import Analytics
import XCTest
@testable import IntroGuide

/// Which intro steps are pending, and answering them.
@MainActor
final class IntroGuideCoordinatorTests: XCTestCase {
    // MARK: - Pending steps

    func testNotAskedConsentIsPending() {
        let (sut, _) = makeSUT()

        XCTAssertEqual(sut.pendingSteps, [.analyticsConsent])
        XCTAssertTrue(sut.isPending)
    }

    func testAnsweredConsentIsNotPending() {
        for stored in ["shared", "not_shared"] {
            let (sut, _) = makeSUT(stored: stored)

            XCTAssertEqual(sut.pendingSteps, [], "stored: \(stored)")
            XCTAssertFalse(sut.isPending, "stored: \(stored)")
        }
    }

    // MARK: - Answering

    func testShareAnswersTheStepAndStoresTheChoice() {
        let (sut, storage) = makeSUT()

        sut.answerAnalyticsConsent(shared: true)

        XCTAssertFalse(sut.isPending)
        XCTAssertEqual(storage.values["analytics.consent"] as? String, "shared")
    }

    func testNotNowAnswersTheStepAndStoresTheChoice() {
        let (sut, storage) = makeSUT()

        sut.answerAnalyticsConsent(shared: false)

        XCTAssertFalse(sut.isPending)
        XCTAssertEqual(storage.values["analytics.consent"] as? String, "not_shared")
    }

    func testPendingReportsTheAnswer() async {
        let (sut, _) = makeSUT()
        XCTAssertTrue(sut.isPending)

        sut.answerAnalyticsConsent(shared: false)

        XCTAssertFalse(sut.isPending)
    }
}

// MARK: - Private Methods

private extension IntroGuideCoordinatorTests {
    func makeSUT(stored: String? = nil) -> (IntroGuideCoordinator, InMemoryUserDefaultsStorage) {
        let storage = InMemoryUserDefaultsStorage()
        if let stored {
            storage.values["analytics.consent"] = stored
        }
        let sut = IntroGuideCoordinator(analyticsConsent: .forTests(storage: storage))
        return (sut, storage)
    }
}
