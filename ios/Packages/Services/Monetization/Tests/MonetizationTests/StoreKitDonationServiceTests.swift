import CoreUtilities
import MonetizationApi
import TestSupport
import XCTest
@testable import Monetization

@MainActor
final class StoreKitDonationServiceTests: XCTestCase {
    private var store: FakeDonationStore!
    private var defaults: InMemoryUserDefaults!
    private var sut: StoreKitDonationService!

    override func setUp() async throws {
        try await super.setUp()
        store = FakeDonationStore()
        defaults = InMemoryUserDefaults()
        sut = StoreKitDonationService(store: store, userDefaults: defaults, isAvailable: true)
    }

    func testLoadOptions_AsksForEveryOption() async throws {
        let options = try await sut.loadOptions()

        XCTAssertEqual(options.map(\.id), DonationProductId.allCases)
    }

    func testLoadOptions_NoneReturned_ThrowsNoProducts() async {
        store.options = []

        do {
            _ = try await sut.loadOptions()
            XCTFail("expected noProducts")
        } catch {
            XCTAssertEqual(error as? DonationError, .noProducts)
        }
    }

    func testPurchase_PassesTheQuantity_ClampedToTheStoreLimit() async {
        _ = await sut.purchase(.one, quantity: 4)
        _ = await sut.purchase(.one, quantity: 25)
        _ = await sut.purchase(.one, quantity: 0)

        XCTAssertEqual(store.purchases.map(\.quantity), [4, 10, 1])
    }

    func testPurchase_Verified_RecordsTheDonation() async {
        let result = await sut.purchase(.ten, quantity: 1)

        XCTAssertEqual(result, .purchased)
        XCTAssertTrue(sut.hasDonated)
    }

    func testPurchase_OtherOutcomes_RecordNothing() async {
        for (storeResult, expected) in [(DonationStorePurchase.cancelled, DonationResult.cancelled), (.pending, .pending), (.failed, .failed)] {
            store.purchaseResult = storeResult

            let result = await sut.purchase(.ten, quantity: 1)

            XCTAssertEqual(result, expected)
        }
        XCTAssertFalse(sut.hasDonated)
    }

    func testPurchase_StoreThrows_Fails() async {
        store.purchaseError = DonationStoreError.unknownProduct

        let result = await sut.purchase(.twentyFive, quantity: 1)

        XCTAssertEqual(result, .failed)
        XCTAssertFalse(sut.hasDonated)
    }

    func testStart_ApprovedDonationArrivingLater_RecordsIt() async {
        sut.start()

        store.deliver(verified: true)

        await waitUntil { self.sut.hasDonated }
    }

    func testStart_UnverifiedDonation_RecordsNothing() async {
        sut.start()

        store.deliver(verified: false)

        // Asserting that nothing happens: let the stream's task run.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(sut.hasDonated)
    }
}
