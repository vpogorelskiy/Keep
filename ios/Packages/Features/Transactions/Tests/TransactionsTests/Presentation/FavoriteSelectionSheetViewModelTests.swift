import XCTest
import AccountsApi
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import Icons
import FavoritesApi
@testable import Transactions

@MainActor
final class FavoriteSelectionSheetViewModelTests: XCTestCase {
    private var actions: [FavoriteSelectionSheetViewModel.Action] = []

    override func setUp() {
        super.setUp()
        actions = []
    }

    // MARK: - Fixtures

    private func makeAccounts() -> [Account] {
        [
            Account(id: "account-1", name: "USD Account", type: .cash, currencyCode: "USD", icon: "dollarsign.circle", color: "#FF0000"),
            Account(id: "account-2", name: "EUR Account", type: .cash, currencyCode: "EUR", icon: "eurosign.circle", color: "#00FF00")
        ]
    }

    private func makeCategories() -> [SpendingCategory] {
        [SpendingCategory(id: "food", name: "Food", parentCategoryId: nil, icon: "cart")]
    }

    private func makeFavorites() -> [Favorite] {
        [
            Favorite(id: "fav-lunch", type: .expense, amount: 12, accountId: "account-1", categoryId: "food", description: "Lunch", order: 0, updatedAt: Date(timeIntervalSince1970: 100)),
            Favorite(id: "fav-salary", type: .income, amount: 800, accountId: "account-2", categoryId: "food", description: "Salary", order: 1, updatedAt: Date(timeIntervalSince1970: 300)),
            Favorite(id: "fav-gym", type: .expense, amount: 25, accountId: "account-1", categoryId: "food", description: "Gym", order: 2, updatedAt: Date(timeIntervalSince1970: 200)),
            Favorite(id: "fav-gym-sub", type: .expense, amount: 99, accountId: "account-1", categoryId: "food", description: "Gym Subscription", order: 3, updatedAt: Date(timeIntervalSince1970: 50))
        ]
    }

    private func makeSut(
        favorites: [Favorite],
        selection: FavoriteSelection = .none
    ) -> FavoriteSelectionSheetViewModel {
        actions = []
        return FavoriteSelectionSheetViewModel(
            favorites: favorites,
            accounts: makeAccounts(),
            categories: makeCategories(),
            selection: selection,
            onAction: { [weak self] in self?.actions.append($0) }
        )
    }

    // MARK: - Browsing and search

    func testSearchResults_MatchName() {
        let sut = makeSut(favorites: makeFavorites())

        sut.query = "gym"
        XCTAssertEqual(sut.searchResults.map(\.id), ["fav-gym", "fav-gym-sub"])

        sut.query = "lunch"
        XCTAssertEqual(sut.searchResults.map(\.id), ["fav-lunch"])
        XCTAssertTrue(sut.allFavorites.isEmpty, "Browsing sections hide while searching")
    }

    func testSearchResults_MatchCategoryAndAccountNames() {
        let sut = makeSut(favorites: makeFavorites())

        sut.query = "eur acc"
        XCTAssertEqual(sut.searchResults.map(\.id), ["fav-salary"])

        sut.query = "foo"
        XCTAssertEqual(sut.searchResults.count, 4, "Every favorite is in Food")
    }

    func testBrowse_FewFavorites_ShowsAllWithoutRecent() {
        let sut = makeSut(favorites: makeFavorites())

        XCTAssertTrue(sut.recentFavorites.isEmpty)
        XCTAssertEqual(sut.allFavorites.map(\.id), ["fav-lunch", "fav-salary", "fav-gym", "fav-gym-sub"])
        XCTAssertTrue(sut.searchResults.isEmpty)
    }

    func testBrowse_ManyFavorites_ShowsThreeMostRecentAboveAll() {
        let favorites = (1...6).map { index in
            Favorite(
                id: "fav-\(index)",
                amount: Amount(Decimal(index)),
                accountId: "account-1",
                categoryId: "food",
                description: "Favorite \(index)",
                order: index,
                updatedAt: Date(timeIntervalSince1970: Double(index))
            )
        }
        let sut = makeSut(favorites: favorites)

        XCTAssertEqual(sut.recentFavorites.map(\.id), ["fav-6", "fav-5", "fav-4"])
        XCTAssertEqual(sut.allFavorites.map(\.id), favorites.map(\.id))
    }

    func testHasName_FollowsSelection() {
        XCTAssertFalse(makeSut(favorites: makeFavorites()).hasName)
        XCTAssertTrue(makeSut(favorites: makeFavorites(), selection: .newName("Taxi")).hasName)
        XCTAssertTrue(makeSut(favorites: makeFavorites(), selection: .favorite(id: "fav-lunch")).hasName)
        XCTAssertFalse(makeSut(favorites: []).hasFavorites)
    }

    // MARK: - Add row

    func testShouldShowAddRow_VisibilityMatrix() {
        let sut = makeSut(favorites: makeFavorites(), selection: .newName("Pending"))

        sut.query = ""
        XCTAssertFalse(sut.shouldShowAddRow)

        sut.query = "pending"
        XCTAssertFalse(sut.shouldShowAddRow, "Exact (case-insensitive) pending match hides the add row")

        sut.query = "gym"
        XCTAssertFalse(sut.shouldShowAddRow, "Exact (case-insensitive) favorite match hides the add row")

        sut.query = "gym s"
        XCTAssertTrue(sut.shouldShowAddRow, "Partial matches still show the add row")

        sut.query = "new name"
        XCTAssertTrue(sut.shouldShowAddRow, "No match at all shows the add row")
    }

    // MARK: - Actions

    func testAddCurrentInput_EmptyQuery_ReturnsFalseWithoutAction() {
        let sut = makeSut(favorites: makeFavorites())
        sut.query = "   "

        XCTAssertFalse(sut.addCurrentInput())
        XCTAssertTrue(actions.isEmpty)
    }

    func testAddCurrentInput_ForwardsNameAndClearsQuery() {
        let sut = makeSut(favorites: makeFavorites(), selection: .favorite(id: "fav-lunch"))
        sut.query = "  Late Pizza  "

        XCTAssertTrue(sut.addCurrentInput())

        XCTAssertEqual(actions, [.useName("Late Pizza")])
        XCTAssertEqual(sut.selection, .newName("Late Pizza"))
        XCTAssertEqual(sut.pendingFavoriteName, "Late Pizza")
        XCTAssertEqual(sut.query, "")
    }

    func testApplyFavorite_DispatchesAndSelectsFavorite() {
        let favorite = makeFavorites()[0]
        let sut = makeSut(favorites: makeFavorites(), selection: .newName("Pending"))

        sut.applyFavorite(favorite)

        XCTAssertEqual(actions, [.applyFavorite(favorite)])
        XCTAssertEqual(sut.selection, .favorite(id: favorite.id))
        XCTAssertNil(sut.pendingFavoriteName)
    }

    func testClearName_ResetsAndDispatches() {
        let sut = makeSut(favorites: makeFavorites(), selection: .favorite(id: "fav-lunch"))
        sut.query = "abc"

        sut.clearName()

        XCTAssertEqual(actions, [.clearName])
        XCTAssertEqual(sut.selection, .none)
        XCTAssertEqual(sut.query, "")
    }

    // MARK: - Selection state

    func testSelectionHelpers_MatchOnlyTheSelectedItem() {
        let favorites = makeFavorites()

        let favoriteSelected = makeSut(favorites: favorites, selection: .favorite(id: "fav-lunch"))
        XCTAssertTrue(favoriteSelected.isFavoriteSelected(favorites[0]))
        XCTAssertFalse(favoriteSelected.isFavoriteSelected(favorites[1]))
        XCTAssertNil(favoriteSelected.pendingFavoriteName)

        let nothingSelected = makeSut(favorites: favorites)
        XCTAssertFalse(nothingSelected.isFavoriteSelected(favorites[0]))
    }

    // MARK: - Rows

    func testRow_ExpenseShowsCategoryAccountAndAmount() {
        let sut = makeSut(favorites: makeFavorites())

        let row = sut.row(for: makeFavorites()[0])

        XCTAssertEqual(row.iconId, "cart")
        XCTAssertEqual(row.title, "Lunch")
        XCTAssertEqual(row.subtitle, Strings.Common.subtitleDetails(category: "Food", account: "USD Account"))
        XCTAssertEqual(row.amount, CurrencyFormatter.format(amount: Amount(12).decimal, currencyCode: "USD"))
        XCTAssertEqual(row.kind, .expense)
    }

    func testRow_WithoutAmountHasNoAmount() {
        let sut = makeSut(favorites: makeFavorites())

        XCTAssertNil(sut.row(for: Favorite(accountId: "account-1", categoryId: "food")).amount)
    }

    func testRow_TransferUsesTransferIconAndAccounts() {
        let sut = makeSut(favorites: makeFavorites())
        let transfer = Favorite(type: .transfer, amount: 50, accountId: "account-1", toAccountId: "account-2")

        let row = sut.row(for: transfer)

        XCTAssertEqual(row.iconId, Icons.Transactions.TransactionType.transfer)
        XCTAssertEqual(row.subtitle, Strings.Common.subtitleTransfer(from: "USD Account", to: "EUR Account"))
        XCTAssertEqual(row.kind, .transfer)
    }

    func testRow_IncomeKindAndUnknownCategoryFallbacks() {
        let sut = makeSut(favorites: makeFavorites())
        let unknown = Favorite(type: .income, accountId: "account-1", categoryId: "unknown")

        let row = sut.row(for: unknown)

        XCTAssertEqual(row.iconId, CatalogIconID.category)
        XCTAssertEqual(row.title, "")
        XCTAssertEqual(row.subtitle, "USD Account")
        XCTAssertEqual(row.kind, .income)
    }
}
