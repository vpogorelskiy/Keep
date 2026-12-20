import AccountsApi
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import FavoritesApi
import Icons
import XCTest
@testable import Favorites

/// What a tile or row shows: `FavoritesViewModel.display(for:)`.
@MainActor
final class FavoritesViewModelPresentationTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() async throws {
        try await super.setUp()
        mockObserveAccounts = MockObserveAccountsUseCaseForVM()
        mockObserveCategories = MockObserveCategoriesUseCaseForVM()
        mockObserveAccounts.send([
            Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", icon: "wallet", color: "#FF0000"),
            Account(id: "acc-2", name: "Savings", type: .cash, currencyCode: "USD", icon: "safe", color: "#00FF00"),
            Account(id: "acc-eur", name: "Euro", type: .bankAccount, currencyCode: "EUR", icon: "bank", color: "#0000FF")
        ])
        mockObserveCategories.send([
            SpendingCategory(id: "cat-1", name: "Food", icon: "cart")
        ])

        let observeFavorites = MockObserveFavoritesUseCase()
        let deleteFavorite = MockDeleteFavoriteUseCase()
        let updateOrder = MockUpdateFavoritesOrderUseCase()
        Container.shared.observeFavoritesUseCase.register { observeFavorites }
        Container.shared.deleteFavoriteUseCase.register { deleteFavorite }
        Container.shared.updateFavoritesOrderUseCase.register { updateOrder }

        sut = FavoritesViewModel(
            deps: FavoritesViewModelTestDeps(
                observeAccountsUseCase: mockObserveAccounts,
                observeCategoriesUseCase: mockObserveCategories
            )
        )
        sut.start()
        await waitUntil { self.sut.accountName(for: "acc-eur") == "Euro" && self.sut.categoryName(for: "cat-1") == "Food" }
    }

    override func tearDown() {
        Container.shared.reset()
        sut = nil
        mockObserveAccounts = nil
        mockObserveCategories = nil
        super.tearDown()
    }

    // Title and accessibility name

    func testTitleUsesDescription() {
        let display = sut.display(for: Favorite(id: "f", accountId: "acc-1", categoryId: "cat-1", description: "Coffee"))
        XCTAssertEqual(display.title, "Coffee")
        XCTAssertEqual(display.accessibilityName, "Coffee")
    }

    func testTitleFallsBackToCategoryName() {
        let display = sut.display(for: Favorite(id: "f", accountId: "acc-1", categoryId: "cat-1"))
        XCTAssertEqual(display.title, "Food")
        XCTAssertEqual(display.accessibilityName, "f")
    }

    func testBlankDescriptionCountsAsMissing() {
        let display = sut.display(for: Favorite(id: "f", accountId: "acc-1", categoryId: "cat-1", description: ""))
        XCTAssertEqual(display.title, "Food")
        XCTAssertEqual(display.accessibilityName, "f")
    }

    // Icon

    func testIconUsesCategoryIcon() {
        XCTAssertEqual(sut.display(for: Favorite(accountId: "acc-1", categoryId: "cat-1")).iconId, "cart")
    }

    func testTransferWithCategoryUsesCategoryIcon() {
        let favorite = Favorite(type: .transfer, accountId: "acc-1", toAccountId: "acc-2", categoryId: "cat-1")
        XCTAssertEqual(sut.display(for: favorite).iconId, "cart")
    }

    func testTransferWithoutCategoryUsesTransferIcon() {
        let favorite = Favorite(type: .transfer, accountId: "acc-1", toAccountId: "acc-2")
        XCTAssertEqual(sut.display(for: favorite).iconId, Icons.Transactions.TransactionType.transfer)
    }

    func testFavoriteWithoutCategoryUsesCatalogueDefault() {
        XCTAssertEqual(sut.display(for: Favorite(type: .income, accountId: "acc-1")).iconId, CatalogIconID.category)
    }

    // Subtitle

    func testSubtitleShowsCategoryAndAccount() {
        let favorite = Favorite(accountId: "acc-1", categoryId: "cat-1")
        XCTAssertEqual(sut.display(for: favorite).subtitle, Strings.Common.subtitleDetails(category: "Food", account: "Cash"))
    }

    func testSubtitleSkipsMissingCategory() {
        XCTAssertEqual(sut.display(for: Favorite(accountId: "acc-1")).subtitle, "Cash")
    }

    func testTransferSubtitleShowsBothAccounts() {
        let favorite = Favorite(type: .transfer, accountId: "acc-1", toAccountId: "acc-2")
        XCTAssertEqual(sut.display(for: favorite).subtitle, Strings.Common.subtitleTransfer(from: "Cash", to: "Savings"))
    }

    func testTransferWithoutDestinationShowsSourceOnly() {
        let favorite = Favorite(type: .transfer, accountId: "acc-1", toAccountId: nil)
        XCTAssertEqual(sut.display(for: favorite).subtitle, "Cash")
    }

    func testSubtitleIsNilWhenNothingIsKnown() {
        XCTAssertNil(sut.display(for: Favorite(accountId: "unknown")).subtitle)
    }

    // Amount

    func testFavoriteWithoutAmountHasNoAmountText() {
        XCTAssertNil(sut.display(for: Favorite(amount: nil, accountId: "acc-1")).amount)
    }

    func testAmountTextDropsTheSign() {
        let negative = sut.display(for: Favorite(amount: Amount(-4.5), accountId: "acc-1")).amount
        let positive = sut.display(for: Favorite(amount: Amount(4.5), accountId: "acc-1")).amount
        XCTAssertNotNil(positive)
        XCTAssertEqual(negative, positive)
    }

    func testAmountUsesTheAccountCurrency() throws {
        let euro = try XCTUnwrap(sut.display(for: Favorite(amount: Amount(2.5), accountId: "acc-eur")).amount)
        let dollar = try XCTUnwrap(sut.display(for: Favorite(amount: Amount(2.5), accountId: "acc-1")).amount)
        XCTAssertNotEqual(euro, dollar)
        XCTAssertEqual(euro, FavoriteAmountFormatter.format(Amount(2.5), currencyCode: "EUR"))
    }

    func testAmountForUnknownAccountIsStillShown() {
        XCTAssertEqual(sut.display(for: Favorite(amount: Amount(3), accountId: "unknown")).amount, "3")
    }

    func testZeroAmountIsAnAmountNotAnyAmount() {
        XCTAssertNotNil(sut.display(for: Favorite(amount: Amount(0), accountId: "acc-1")).amount)
    }

    // Money kind

    func testMoneyKindFollowsTransactionType() {
        XCTAssertEqual(sut.display(for: Favorite(type: .expense, accountId: "acc-1")).kind, .expense)
        XCTAssertEqual(sut.display(for: Favorite(type: .income, accountId: "acc-1")).kind, .income)
        XCTAssertEqual(sut.display(for: Favorite(type: .transfer, accountId: "acc-1")).kind, .transfer)
    }

    func testIncomeAmountHasNoSignEither() {
        let income = sut.display(for: Favorite(type: .income, amount: Amount(2500), accountId: "acc-1"))
        let expense = sut.display(for: Favorite(type: .expense, amount: Amount(2500), accountId: "acc-1"))
        XCTAssertEqual(income.amount, expense.amount)
    }

    // MARK: - Private Variables

    private var sut: FavoritesViewModel!
    private var mockObserveAccounts: MockObserveAccountsUseCaseForVM!
    private var mockObserveCategories: MockObserveCategoriesUseCaseForVM!
}
