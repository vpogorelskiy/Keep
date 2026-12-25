import Analytics
import Assets
import CoreDomain
import TestSupport
import WalletPaymentsApi
import XCTest
@testable import WalletPayments

@MainActor
final class MerchantCategoriesViewModelTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        deps = FakeMerchantCategoriesDeps()
        deps.categories.send([groceries, pets])
        sut = MerchantCategoriesViewModel(deps: deps)
    }

    override func tearDown() async throws {
        observing?.cancel()
        observing = nil
    }

    // MARK: - List

    func testRows_showEachMerchantWithItsCategory_inTheStoresOrder() async throws {
        deps.merchants.stored = [try mapping("Benu Apoteka", "pets"), try mapping("Lidl", "groceries")]

        startObserving()
        await waitUntil { self.sut.rows.count == 2 }

        XCTAssertEqual(sut.rows.map(\.merchant), ["Benu Apoteka", "Lidl"])
        XCTAssertEqual(sut.rows.last?.categoryName, "Groceries")
        XCTAssertEqual(sut.rows.last?.categoryIconId, "salad")
        XCTAssertFalse(sut.isEmpty)
    }

    func testMappingToADeletedCategory_showsNoCategory_andComesBackWithIt() async throws {
        deps.merchants.stored = [try mapping("Pet Zone Sm", "gone")]
        startObserving()
        await waitUntil { self.sut.hasLoaded }

        XCTAssertNil(sut.rows.first?.categoryId)
        XCTAssertNil(sut.rows.first?.categoryName)

        deps.categories.send([groceries, pets, SpendingCategory(id: "gone", name: "Pet food")])

        await waitUntil { self.sut.rows.first?.categoryName == "Pet food" }
    }

    func testNoMerchants_isEmptyOnceLoaded() async {
        XCTAssertFalse(sut.isEmpty, "not before the first load")

        startObserving()
        await waitUntil { self.sut.hasLoaded }

        XCTAssertTrue(sut.isEmpty)
    }

    // MARK: - Change

    func testPickedCategory_isSavedUnderTheMerchantsIdAndSpelling() async throws {
        let lidl = try mapping("Lidl", "groceries")
        deps.merchants.stored = [lidl]
        startObserving()
        await waitUntil { self.sut.rows.count == 1 }

        await sut.changeCategory("pets", forMerchantId: lidl.id)

        XCTAssertEqual(deps.merchants.saved, [MerchantCategory(id: lidl.id, merchant: "Lidl", categoryId: "pets")])
        await waitUntil { self.sut.rows.first?.categoryName == "Pets" }
    }

    func testPickedTheSameCategory_writesNothing() async throws {
        let lidl = try mapping("Lidl", "groceries")
        deps.merchants.stored = [lidl]
        startObserving()
        await waitUntil { self.sut.rows.count == 1 }

        await sut.changeCategory("groceries", forMerchantId: lidl.id)

        XCTAssertTrue(deps.merchants.saved.isEmpty)
    }

    func testChangeFails_showsAToastAndTracksIt() async throws {
        let lidl = try mapping("Lidl", "groceries")
        deps.merchants.stored = [lidl]
        startObserving()
        await waitUntil { self.sut.rows.count == 1 }
        deps.merchants.writeError = NSError(domain: "document", code: 1)

        await sut.changeCategory("pets", forMerchantId: lidl.id)

        XCTAssertEqual(sut.toast?.message, Strings.WalletPayments.merchantChangeFailed)
        XCTAssertEqual(deps.spyAnalytics.errors, [Constants.trackedError(operation: "write")])
        XCTAssertEqual(sut.rows.first?.categoryId, "groceries", "the row keeps what the store has")
    }

    // MARK: - Delete

    func testDelete_removesTheMerchant() async throws {
        let lidl = try mapping("Lidl", "groceries")
        deps.merchants.stored = [lidl, try mapping("Benu Apoteka", "pets")]
        startObserving()
        await waitUntil { self.sut.rows.count == 2 }

        await sut.delete(try XCTUnwrap(sut.rows.first { $0.id == lidl.id }))

        XCTAssertEqual(deps.merchants.deletedIds, [lidl.id])
        await waitUntil { self.sut.rows.map(\.merchant) == ["Benu Apoteka"] }
    }

    func testDeleteFails_showsAToastAndKeepsTheRow() async throws {
        deps.merchants.stored = [try mapping("Lidl", "groceries")]
        startObserving()
        await waitUntil { self.sut.rows.count == 1 }
        deps.merchants.writeError = NSError(domain: "document", code: 1)

        await sut.delete(try XCTUnwrap(sut.rows.first))

        XCTAssertEqual(sut.toast?.message, Strings.WalletPayments.merchantDeleteFailed)
        XCTAssertEqual(deps.spyAnalytics.errors, [Constants.trackedError(operation: "delete")])
        XCTAssertEqual(sut.rows.count, 1)
    }

    func testChangeCancelled_showsNothingAndTracksNothing() async throws {
        let lidl = try mapping("Lidl", "groceries")
        deps.merchants.stored = [lidl]
        startObserving()
        await waitUntil { self.sut.rows.count == 1 }
        deps.merchants.writeError = CancellationError()

        await sut.changeCategory("pets", forMerchantId: lidl.id)

        XCTAssertNil(sut.toast)
        XCTAssertTrue(deps.spyAnalytics.errors.isEmpty)
    }

    /// The merchant was removed (here or on another device) while the picker was open.
    func testChangeForAMerchantThatIsGone_writesNothing() async throws {
        deps.merchants.stored = [try mapping("Lidl", "groceries")]
        startObserving()
        await waitUntil { self.sut.rows.count == 1 }

        await sut.changeCategory("pets", forMerchantId: "gone")

        XCTAssertTrue(deps.merchants.saved.isEmpty)
        XCTAssertNil(sut.toast)
    }

    /// The router hands the picked category back through `MerchantCategoriesContext`.
    func testContextSetCategory_savesThePick() async throws {
        let lidl = try mapping("Lidl", "groceries")
        deps.merchants.stored = [lidl]
        startObserving()
        await waitUntil { self.sut.rows.count == 1 }
        let context: MerchantCategoriesContext = sut

        context.setCategory("pets", forMerchantId: lidl.id)

        await waitUntil { self.deps.merchants.saved.map(\.categoryId) == ["pets"] }
    }

    // MARK: - Private Variables

    private var deps: FakeMerchantCategoriesDeps!
    private var sut: MerchantCategoriesViewModel!
    /// The screen's `.task`: `start()` returns only when it is cancelled.
    private var observing: Task<Void, Never>?
    private let groceries = SpendingCategory(id: "groceries", name: "Groceries", icon: "salad")
    private let pets = SpendingCategory(id: "pets", name: "Pets", icon: "dog")

    // MARK: - Constants

    private enum Constants {
        static func trackedError(operation: String) -> [String: String] {
            ["layer": "presentation", "entity_type": "merchant_category", "operation": operation]
        }
    }
}

// MARK: - Private Methods

private extension MerchantCategoriesViewModelTests {
    func startObserving() {
        observing = Task { [sut] in await sut?.start() }
    }

    func mapping(
        _ merchant: String,
        _ categoryId: String
    ) throws -> MerchantCategory {
        try XCTUnwrap(MerchantCategory(merchant: merchant, categoryId: categoryId))
    }
}
