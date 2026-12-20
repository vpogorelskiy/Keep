import AccountsApi
import CategoriesApi
import Combine
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import FavoritesApi
import TagsApi
import TransactionsApi
import XCTest
@testable import Favorites

@MainActor
final class AddFavoriteViewModelTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() {
        super.setUp()
        mockObserveAccounts = MockObserveAccountsUseCaseForForm()
        mockObserveCategories = MockObserveCategoriesUseCaseForForm()
        mockCreateFavorite = MockCreateFavoriteUseCase()
        mockUpdateFavorite = MockUpdateFavoriteUseCase()
        mockDeleteFavorite = MockDeleteFavoriteUseCase()
        mockGetFavorites = MockGetFavoritesUseCase()
        mockUserDefaults = MockUserDefaultsStorage()

        mockObserveAccounts.send([
            Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", icon: "wallet", color: "#FF0000"),
            Account(id: "acc-2", name: "Savings", type: .bankAccount, currencyCode: "USD", icon: "safe", color: "#00FF00")
        ])
        mockObserveCategories.send([
            SpendingCategory(id: "cat-1", name: "Food", icon: "cart")
        ])

        let createUC = mockCreateFavorite!
        let updateUC = mockUpdateFavorite!
        let deleteUC = mockDeleteFavorite!
        let getUC = mockGetFavorites!
        let userDef = mockUserDefaults!
        Container.shared.createFavoriteUseCase.register { createUC }
        Container.shared.updateFavoriteUseCase.register { updateUC }
        Container.shared.deleteFavoriteUseCase.register { deleteUC }
        Container.shared.getFavoritesUseCase.register { getUC }
        Container.shared.userDefaultsStorage.register { userDef }
    }

    override func tearDown() {
        Container.shared.reset()
        sut = nil
        mockObserveAccounts = nil
        mockObserveCategories = nil
        mockCreateFavorite = nil
        mockUpdateFavorite = nil
        mockDeleteFavorite = nil
        mockGetFavorites = nil
        mockUserDefaults = nil
        super.tearDown()
    }

    // Initial state

    func testNewFavoriteDefaults() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))

        XCTAssertEqual(sut.type, .expense)
        XCTAssertFalse(sut.hasAmount)
        XCTAssertTrue(sut.description.isEmpty)
        XCTAssertFalse(sut.isEditing)
        XCTAssertFalse(sut.isFormValid, "An expense needs a category")
    }

    func testPrefillAccountAndCategoryMakesFormValid() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill(accountId: "acc-1", categoryId: "cat-1")))

        XCTAssertTrue(sut.isFormValid)
        XCTAssertEqual(sut.fromCurrencyCode, "USD")
    }

    // Account

    func testNewFavoriteStartsOnTheDefaultAccount() async {
        mockUserDefaults.defaultAccountId = "acc-2"
        mockUserDefaults.lastUsedAccountId = "acc-1"
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))

        XCTAssertEqual(sut.fromAccountRowViewModel.state.title, "Savings")
    }

    func testNewFavoriteFallsBackToLastUsedThenFirstAccount() async {
        mockUserDefaults.defaultAccountId = "deleted"
        mockUserDefaults.lastUsedAccountId = "acc-2"
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))
        XCTAssertEqual(sut.fromAccountRowViewModel.state.title, "Savings")

        mockUserDefaults.lastUsedAccountId = "deleted"
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))
        XCTAssertEqual(sut.fromAccountRowViewModel.state.title, "Cash")
    }

    func testPrefilledAccountBeatsTheDefault() async {
        mockUserDefaults.defaultAccountId = "acc-2"
        await makeStartedSut(.create(prefill: AddFavoritePrefill(accountId: "acc-1")))

        XCTAssertEqual(sut.fromAccountRowViewModel.state.title, "Cash")
    }

    func testEditKeepsTheFavoritesAccount() async {
        mockUserDefaults.defaultAccountId = "acc-2"
        mockGetFavorites.favoritesToReturn = [Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1")]
        await makeStartedSut(.edit(favoriteId: "fav-1"))

        XCTAssertEqual(sut.fromAccountRowViewModel.state.title, "Cash")
    }

    // Category

    func testClearingTheCategoryMakesAnExpenseInvalid() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill(accountId: "acc-1", categoryId: "cat-1")))
        XCTAssertTrue(sut.isFormValid)

        sut.setCategory(categoryId: nil)

        XCTAssertFalse(sut.categoryRowViewModel.state.isLoaded)
        XCTAssertFalse(sut.isFormValid)
    }

    // Amount

    func testKeypadBuildsAmountAndClearAmountReturnsToAnyAmount() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))

        sut.pressKey(.digit(4))
        sut.pressKey(.decimalSeparator)
        sut.pressKey(.digit(5))
        XCTAssertEqual(sut.amount, "4.5")
        XCTAssertTrue(sut.hasAmount)

        sut.clearAmount()
        XCTAssertFalse(sut.hasAmount)
    }

    // Transfer

    func testTransferNeedsADifferentDestinationAccount() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill(accountId: "acc-1")))
        sut.type = .transfer

        XCTAssertFalse(sut.isFormValid, "No destination yet")
        sut.setToAccountId(accountId: "acc-1")
        XCTAssertFalse(sut.isFormValid, "Same account")
        sut.setToAccountId(accountId: "acc-2")
        XCTAssertTrue(sut.isFormValid, "A transfer needs no category")
    }

    func testSavingATransferKeepsItsDestination() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill(accountId: "acc-1")))
        sut.type = .transfer
        sut.setToAccountId(accountId: "acc-2")
        sut.description = "  Savings  "

        let ok = await sut.saveFavorite()

        XCTAssertTrue(ok)
        let saved = mockCreateFavorite.createdFavorites.first
        XCTAssertEqual(saved?.toAccountId, "acc-2")
        XCTAssertNil(saved?.categoryId)
        XCTAssertEqual(saved?.description, "Savings")
        XCTAssertNil(saved?.amount)
    }

    func testSavingAnExpenseDropsADestination() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill(accountId: "acc-1", categoryId: "cat-1")))
        sut.setToAccountId(accountId: "acc-2")
        sut.pressKey(.digit(7))

        let ok = await sut.saveFavorite()

        XCTAssertTrue(ok)
        XCTAssertNil(mockCreateFavorite.createdFavorites.first?.toAccountId)
        XCTAssertEqual(mockCreateFavorite.createdFavorites.first?.amount, Amount(7))
    }

    // Edit

    func testEditLoadsTheFavoriteAndSavesChanges() async {
        mockGetFavorites.favoritesToReturn = [
            Favorite(id: "fav-1", type: .transfer, amount: 100, accountId: "acc-1", toAccountId: "acc-2", description: "Savings", tags: ["b", "a"])
        ]
        await makeStartedSut(.edit(favoriteId: "fav-1"))

        XCTAssertTrue(sut.isEditing)
        XCTAssertEqual(sut.type, .transfer)
        XCTAssertEqual(sut.amount, "100")
        XCTAssertEqual(sut.tags, ["a", "b"])
        XCTAssertTrue(sut.isFormValid)

        sut.clearAmount()
        let ok = await sut.saveFavorite()

        XCTAssertTrue(ok)
        XCTAssertEqual(mockUpdateFavorite.updatedFavorites.first?.id, "fav-1")
        XCTAssertNil(mockUpdateFavorite.updatedFavorites.first?.amount)
        XCTAssertEqual(mockUpdateFavorite.updatedFavorites.first?.toAccountId, "acc-2")
    }

    func testDeleteRemovesTheEditedFavorite() async {
        mockGetFavorites.favoritesToReturn = [Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1")]
        await makeStartedSut(.edit(favoriteId: "fav-1"))

        let ok = await sut.deleteFavorite()

        XCTAssertTrue(ok)
        XCTAssertEqual(mockDeleteFavorite.deletedIds, ["fav-1"])
    }

    func testDeleteFailureSetsError() async {
        mockGetFavorites.favoritesToReturn = [Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1")]
        mockDeleteFavorite.shouldThrowError = true
        await makeStartedSut(.edit(favoriteId: "fav-1"))

        let ok = await sut.deleteFavorite()

        XCTAssertFalse(ok)
        XCTAssertNotNil(sut.error)
    }

    func testDeleteDoesNothingForANewFavorite() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))

        let ok = await sut.deleteFavorite()

        XCTAssertFalse(ok)
        XCTAssertTrue(mockDeleteFavorite.deletedIds.isEmpty)
    }

    // Tags

    func testToggleTagAddsSortedAndRemoves() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))

        sut.toggleTag("work")
        sut.toggleTag("family")
        XCTAssertEqual(sut.tags, ["family", "work"])
        sut.toggleTag("work")
        XCTAssertEqual(sut.tags, ["family"])
    }

    func testToggleTagNormalizes() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))

        sut.toggleTag(" Work\n")
        sut.toggleTag("WORK")

        XCTAssertEqual(sut.tags, [])
    }

    func testSavingNormalizesTagsSetThroughThePicker() async {
        await makeStartedSut(.create(prefill: AddFavoritePrefill(accountId: "acc-1", categoryId: "cat-1")))
        sut.tags = ["Coffee ", "coffee"]

        let ok = await sut.saveFavorite()

        XCTAssertTrue(ok)
        XCTAssertEqual(mockCreateFavorite.createdFavorites.first?.tags, ["coffee"])
    }

    func testTagRowShowsSelectedThenRecentThenOtherTags() async {
        recentTags = ["trip", "work"]
        allTags = ["family", "trip", "work"]
        await makeStartedSut(.create(prefill: AddFavoritePrefill()))

        sut.toggleTag("work")

        XCTAssertEqual(sut.tagChips, [
            TagChipState(value: "work", isSelected: true),
            TagChipState(value: "trip", isSelected: false),
            TagChipState(value: "family", isSelected: false)
        ])
    }

    // MARK: - Private Variables

    private var recentTags: [String] = []
    private var allTags: [String] = []
    private var sut: AddFavoriteViewModel!
    private var mockObserveAccounts: MockObserveAccountsUseCaseForForm!
    private var mockObserveCategories: MockObserveCategoriesUseCaseForForm!
    private var mockCreateFavorite: MockCreateFavoriteUseCase!
    private var mockUpdateFavorite: MockUpdateFavoriteUseCase!
    private var mockDeleteFavorite: MockDeleteFavoriteUseCase!
    private var mockGetFavorites: MockGetFavoritesUseCase!
    private var mockUserDefaults: MockUserDefaultsStorage!
}

// MARK: - Private Methods

private extension AddFavoriteViewModelTests {
    /// Builds the view model, starts it and waits until it has loaded.
    func makeStartedSut(_ mode: AddFavoriteViewModel.Mode) async {
        sut = AddFavoriteViewModel(
            deps: AddFavoriteTestDeps(
                observeAccountsUseCase: mockObserveAccounts,
                observeCategoriesUseCase: mockObserveCategories,
                getTransactionsUseCase: StubGetTransactionsUseCase(),
                getRecentTagsUseCase: StubGetRecentTagsUseCase(tags: recentTags),
                getTagsUseCase: StubGetTagsUseCase(tags: allTags)
            ),
            mode: mode
        )
        sut.start()
        await waitUntil { !self.sut.isLoading }
    }
}

// MARK: - Helper Mocks

private struct AddFavoriteTestDeps: AddFavoriteViewModelDeps {
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let getTransactionsUseCase: GetTransactionsUseCase
    let getRecentTagsUseCase: GetRecentTagsUseCase
    let getTagsUseCase: GetTagsUseCase
}

private struct StubGetRecentTagsUseCase: GetRecentTagsUseCase {
    let tags: [String]

    func execute() -> [String] { tags }
}

private struct StubGetTagsUseCase: GetTagsUseCase {
    let tags: [String]

    func execute() async throws -> [TagUsage] { tags.map { TagUsage(name: $0, count: 1) } }
}

private final class StubGetTransactionsUseCase: GetTransactionsUseCase {
    func execute(predicates: [TransactionPredicate]) async throws -> [CoreDomain.Transaction] { [] }
    func execute(ids: [String]) async throws -> [CoreDomain.Transaction] { [] }
}

final class MockObserveAccountsUseCaseForForm: ObserveAccountsUseCase, @unchecked Sendable {
    // MARK: - Public Variables

    let subject = CurrentValueSubject<[Account], Never>([])

    // MARK: - Public Methods

    func execute() -> AnyPublisher<[Account], Never> {
        subject.eraseToAnyPublisher()
    }

    func send(_ accounts: [Account]) {
        subject.send(accounts)
    }
}

final class MockObserveCategoriesUseCaseForForm: ObserveCategoriesUseCase, @unchecked Sendable {
    // MARK: - Public Variables

    let subject = CurrentValueSubject<[SpendingCategory], Never>([])

    // MARK: - Public Methods

    func execute() -> AnyPublisher<[SpendingCategory], Never> {
        subject.eraseToAnyPublisher()
    }

    func send(_ categories: [SpendingCategory]) {
        subject.send(categories)
    }
}
