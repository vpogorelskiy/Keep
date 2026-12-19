import Analytics
import MonetizationApi
import TestSupport
import XCTest
@testable import Monetization

@MainActor
final class DonationViewModelTests: XCTestCase {
    private var donationService: FakeDonationService!
    private var analytics: RecordingAnalytics!
    private var sut: DonationViewModel!

    override func setUp() async throws {
        try await super.setUp()
        donationService = FakeDonationService()
        analytics = RecordingAnalytics()
        sut = DonationViewModel(deps: Deps(donationService: donationService, analytics: analytics), source: .settings)
    }

    // MARK: - Loading

    func testLoad_ShowsTheOptionsInOrder() async {
        XCTAssertEqual(sut.content, .loading)

        await sut.load()

        XCTAssertEqual(sut.content, .options(DonationFixtures.options))
    }

    func testLoad_NoProducts_IsUnavailableAndTracked() async {
        donationService.loadResult = .failure(DonationError.noProducts)

        await sut.load()

        XCTAssertEqual(sut.content, .unavailable)
        XCTAssertEqual(analytics.errorCount, 1)
    }

    func testLoad_StoreError_IsUnavailable_TryAgainLoadsThem() async {
        donationService.loadResult = .failure(URLError(.notConnectedToInternet))
        await sut.load()
        XCTAssertEqual(sut.content, .unavailable)

        donationService.loadResult = .success(DonationFixtures.options)
        await sut.load()

        XCTAssertEqual(sut.content, .options(DonationFixtures.options))
        XCTAssertEqual(donationService.loadCount, 2)
    }

    func testLoad_Cancelled_KeepsLoadingWithoutAnError() async {
        donationService.loadResult = .failure(CancellationError())

        await sut.load()

        XCTAssertEqual(sut.content, .loading)
        XCTAssertEqual(analytics.errorCount, 0)
    }

    // MARK: - Selecting

    func testInitially_SmallTipTimesOneIsSelected() async {
        await sut.load()

        XCTAssertEqual(sut.selection, .one)
        XCTAssertEqual(sut.quantity, 1)
        XCTAssertEqual(sut.total, Decimal(string: "0.99")!.formatted(DonationFixtures.style))
    }

    func testSelect_ChangesTheTotalAndBuysNothing() async {
        await sut.load()
        sut.quantity = 2

        sut.select(.ten)

        XCTAssertEqual(sut.selection, .ten)
        XCTAssertEqual(sut.selectedOption?.id, .ten)
        XCTAssertEqual(sut.total, Decimal(string: "19.98")!.formatted(DonationFixtures.style))
        XCTAssertTrue(donationService.purchases.isEmpty)
        XCTAssertEqual(sut.content, .options(DonationFixtures.options))
    }

    func testTotal_IsNilUntilTheOptionsLoad() {
        XCTAssertNil(sut.total)
        XCTAssertNil(sut.selectedOption)
    }

    // MARK: - Buying

    func testBuy_PurchasesTheSelectionWithTheQuantity_ShowsThankYouAndTracks() async {
        await sut.load()
        sut.select(.ten)
        sut.quantity = 3

        await sut.buy()

        XCTAssertEqual(sut.content, .thankYou)
        XCTAssertEqual(donationService.purchases.map(\.id), [.ten])
        XCTAssertEqual(donationService.purchases.map(\.quantity), [3])
        let event = try? XCTUnwrap(analytics.events.last { $0.name == "donation_finished" })
        XCTAssertEqual(event?.parameters["tier"], "10")
        XCTAssertEqual(event?.parameters["quantity"], "3")
        XCTAssertEqual(event?.parameters["result"], "purchased")
        XCTAssertEqual(event?.parameters["source"], "settings")
    }

    func testBuy_Cancelled_StaysOnTheOptionsWithoutAMessage() async {
        await sut.load()
        donationService.purchaseResult = .cancelled

        await sut.buy()

        XCTAssertEqual(sut.content, .options(DonationFixtures.options))
        XCTAssertNil(sut.message)
        XCTAssertFalse(sut.isPurchasing)
    }

    func testBuy_Pending_SaysItWaitsForApproval() async {
        await sut.load()
        donationService.purchaseResult = .pending

        await sut.buy()

        XCTAssertEqual(sut.message, .pending)
        XCTAssertEqual(sut.content, .options(DonationFixtures.options))
    }

    func testBuy_Failed_ShowsTheErrorInTheSheet_NextAttemptClearsIt() async {
        await sut.load()
        sut.select(.twentyFive)
        donationService.purchaseResult = .failed
        await sut.buy()
        XCTAssertEqual(sut.message, .failed)

        donationService.purchaseResult = .purchased
        await sut.buy()

        XCTAssertNil(sut.message)
        XCTAssertEqual(sut.content, .thankYou)
    }

    func testWhileAPurchaseRuns_BuyingAgainAndSelectingAreIgnored() async {
        await sut.load()
        sut.select(.ten)
        donationService.holdsPurchase = true

        async let first: Void = sut.buy()
        await waitUntil { self.sut.isPurchasing }
        sut.select(.twentyFive)
        await sut.buy()
        donationService.release()
        await first

        XCTAssertEqual(donationService.purchases.map(\.id), [.ten])
        XCTAssertEqual(sut.selection, .ten)
    }

    func testBuy_BeforeTheOptionsLoad_DoesNothing() async {
        await sut.buy()

        XCTAssertTrue(donationService.purchases.isEmpty)
        XCTAssertEqual(sut.content, .loading)
    }

    // MARK: - Analytics

    func testEveryResult_IsTrackedWithItsName() async {
        await sut.load()
        for (result, name) in [(DonationResult.cancelled, "cancelled"), (.pending, "pending"), (.failed, "failed")] {
            donationService.purchaseResult = result
            await sut.buy()
            XCTAssertEqual(analytics.events.last?.parameters["result"], name)
        }
    }
}

// MARK: - Private Methods

private extension DonationViewModelTests {
    struct Deps: DonationViewModelDeps {
        let donationService: any DonationService
        let analytics: any AnalyticsService
    }
}
