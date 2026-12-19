import XCTest
@testable import Monetization

final class SupportPromptPolicyTests: XCTestCase {
    private let sut = SupportPromptPolicy(calendar: Calendar(identifier: .gregorian))
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testAtTheThresholds_Shows() {
        XCTAssertTrue(sut.shouldShow(facts(), now: now))
    }

    func testBelowThirtyTransactions_DoesNotShow() {
        XCTAssertFalse(sut.shouldShow(facts(transactions: 29), now: now))
    }

    func testBeforeFourteenDays_DoesNotShow() {
        XCTAssertFalse(sut.shouldShow(facts(days: 13), now: now))
    }

    func testWithoutAStartDate_DoesNotShow() {
        let facts = SupportPromptFacts(
            transactionsAdded: 100,
            countingSince: nil,
            hasDonated: false,
            wasShown: false,
            reviewRequestedThisSession: false
        )

        XCTAssertFalse(sut.shouldShow(facts, now: now))
    }

    func testAfterADonation_DoesNotShow() {
        XCTAssertFalse(sut.shouldShow(facts(hasDonated: true), now: now))
    }

    func testOnceShown_NeverShowsAgain() {
        XCTAssertFalse(sut.shouldShow(facts(wasShown: true), now: now))
    }

    func testInALaunchThatAskedForAReview_DoesNotShow() {
        XCTAssertFalse(sut.shouldShow(facts(reviewRequested: true), now: now))
    }
}

// MARK: - Private Methods

private extension SupportPromptPolicyTests {
    func facts(
        transactions: Int = 30,
        days: Int = 14,
        hasDonated: Bool = false,
        wasShown: Bool = false,
        reviewRequested: Bool = false
    ) -> SupportPromptFacts {
        SupportPromptFacts(
            transactionsAdded: transactions,
            countingSince: Calendar(identifier: .gregorian).date(byAdding: .day, value: -days, to: now),
            hasDonated: hasDonated,
            wasShown: wasShown,
            reviewRequestedThisSession: reviewRequested
        )
    }
}
