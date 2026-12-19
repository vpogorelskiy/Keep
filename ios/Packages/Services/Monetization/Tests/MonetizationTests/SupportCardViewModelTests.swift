import Analytics
import CoreUtilities
import MonetizationApi
import XCTest
@testable import Monetization

@MainActor
final class SupportCardViewModelTests: XCTestCase {
    private var userDefaults: InMemoryUserDefaults!
    private var donationService: FakeDonationService!
    private var analytics: RecordingAnalytics!
    private var reviewRequested = false
    private var now = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() async throws {
        try await super.setUp()
        userDefaults = InMemoryUserDefaults()
        donationService = FakeDonationService()
        analytics = RecordingAnalytics()
        reviewRequested = false
    }

    func testFirstTransactionSeen_StartsTheCount() {
        userDefaults.appReviewTransactionsCreated = 1
        let sut = makeSUT()

        sut.evaluate()

        XCTAssertEqual(userDefaults.supportCardCountingSince, now)
        XCTAssertFalse(sut.isVisible)
    }

    func testNoTransactions_DoesNotStartTheCount() {
        let sut = makeSUT()

        sut.evaluate()

        XCTAssertNil(userDefaults.supportCardCountingSince)
    }

    func testCountAlreadyStarted_KeepsItsDate() {
        let started = now.addingTimeInterval(-Constants.day)
        userDefaults.appReviewTransactionsCreated = 5
        userDefaults.supportCardCountingSince = started

        makeSUT().evaluate()

        XCTAssertEqual(userDefaults.supportCardCountingSince, started)
    }

    func testThresholdsMet_ShowsOnceRecordsItAndTracks() {
        seedEligible()
        let sut = makeSUT()

        sut.evaluate()
        sut.evaluate()

        XCTAssertTrue(sut.isVisible)
        XCTAssertTrue(userDefaults.supportCardShown)
        XCTAssertEqual(analytics.events.map(\.name), ["support_card_shown"])
    }

    func testShownInAnEarlierLaunch_StaysHidden() {
        seedEligible()
        userDefaults.supportCardShown = true
        let sut = makeSUT()

        sut.evaluate()

        XCTAssertFalse(sut.isVisible)
        XCTAssertTrue(analytics.events.isEmpty)
    }

    func testReviewPromptAskedThisLaunch_StaysHidden() {
        seedEligible()
        reviewRequested = true
        let sut = makeSUT()

        sut.evaluate()

        XCTAssertFalse(sut.isVisible)
        XCTAssertFalse(userDefaults.supportCardShown)
    }

    func testAfterADonation_StaysHidden() {
        seedEligible()
        donationService.hasDonated = true
        let sut = makeSUT()

        sut.evaluate()

        XCTAssertFalse(sut.isVisible)
    }

    func testDismiss_HidesAndTracks() {
        seedEligible()
        let sut = makeSUT()
        sut.evaluate()

        sut.dismiss()
        sut.evaluate()

        XCTAssertFalse(sut.isVisible)
        XCTAssertEqual(analytics.events.map(\.name), ["support_card_shown", "support_card_dismissed"])
    }

    func testDonationSheetClosed_AfterADonation_HidesTheCard() {
        seedEligible()
        let sut = makeSUT()
        sut.evaluate()

        donationService.hasDonated = true
        sut.donationSheetClosed()

        XCTAssertFalse(sut.isVisible)
    }

    /// A build with tips off (Release 1.0): no card and nothing recorded, but the count still starts.
    func testTipsOff_ThresholdsMet_StaysHiddenAndUnrecorded() {
        donationService.isAvailable = false
        seedEligible()
        let sut = makeSUT()

        sut.evaluate()

        XCTAssertFalse(sut.isVisible)
        XCTAssertFalse(userDefaults.supportCardShown)
        XCTAssertTrue(analytics.events.isEmpty)
    }

    func testTipsOff_FirstTransactionSeen_StillStartsTheCount() {
        donationService.isAvailable = false
        userDefaults.appReviewTransactionsCreated = 1
        let sut = makeSUT()

        sut.evaluate()

        XCTAssertEqual(userDefaults.supportCardCountingSince, now)
        XCTAssertFalse(sut.isVisible)
    }

    /// The count started under a build with tips off; the first launch with tips on shows the card.
    func testTipsTurnedOnLater_ShowsTheCardOnceThePolicyAgrees() {
        donationService.isAvailable = false
        userDefaults.appReviewTransactionsCreated = 30
        makeSUT().evaluate()
        now = now.addingTimeInterval(14 * Constants.day)
        makeSUT().evaluate()
        XCTAssertFalse(userDefaults.supportCardShown)

        donationService.isAvailable = true
        let sut = makeSUT()
        sut.evaluate()

        XCTAssertTrue(sut.isVisible)
        XCTAssertTrue(userDefaults.supportCardShown)
        XCTAssertEqual(analytics.events.map(\.name), ["support_card_shown"])
    }

    func testDonationSheetClosed_WithoutADonation_KeepsTheCard() {
        seedEligible()
        let sut = makeSUT()
        sut.evaluate()

        sut.donationSheetClosed()

        XCTAssertTrue(sut.isVisible)
    }
}

// MARK: - Private Methods

private extension SupportCardViewModelTests {
    struct Deps: SupportCardViewModelDeps {
        let userDefaults: UserDefaultsStorageProtocol
        let donationService: any DonationService
        let analytics: any AnalyticsService
        let reviewRequested: () -> Bool

        var hasRequestedReviewThisSession: Bool { reviewRequested() }
    }

    enum Constants {
        static let day: TimeInterval = 86_400
    }

    func makeSUT() -> SupportCardViewModel {
        SupportCardViewModel(
            deps: Deps(
                userDefaults: userDefaults,
                donationService: donationService,
                analytics: analytics,
                reviewRequested: { [unowned self] in reviewRequested }
            ),
            policy: SupportPromptPolicy(calendar: Calendar(identifier: .gregorian)),
            now: { [unowned self] in now }
        )
    }

    func seedEligible() {
        userDefaults.appReviewTransactionsCreated = 30
        userDefaults.supportCardCountingSince = now.addingTimeInterval(-14 * Constants.day)
    }
}
