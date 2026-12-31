import AccountsApi
import Analytics
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import FavoritesApi
import TagsApi
import TestSupport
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
        analytics = SpyAnalyticsService()

        mockObserveAccounts.send([
            Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", icon: "wallet", color: "#FF0000"),
            Account(id: "acc-2", name: "Savings", type: .bankAccount, currencyCode: "USD", icon: "safe", color: "#00FF00")
        ])
        mockObserveCategories.send([
            SpendingCategory(id: "cat-1", name: "Food", icon: "cart")
        ])
    }

    override func tearDown() {
        observation?.cancel()
        observation = nil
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

    // Returning from a picker

    func testObservingAgainKeepsWhatTheUserEntered() async {
        mockGetFavorites.favoritesToReturn = [Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1", description: "Coffee")]
        await makeStartedSut(.edit(favoriteId: "fav-1"))
        XCTAssertEqual(sut.description, "Coffee")
        sut.description = "Tea"

        observation?.cancel() // A picker covers the form…
        await waitUntil { self.mockObserveAccounts.stream.activeStreamCount == 0 }
        sut.setFromAccountId(accountId: "acc-2")
        appear() // …and closes, so the screen's `.task` runs again.
        await waitUntil { self.mockObserveAccounts.stream.activeStreamCount == 1 }

        // Nothing to wait for: give a second load time to overwrite the fields if it were going to.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(sut.description, "Tea")
        XCTAssertEqual(sut.fromAccountRowViewModel.state.title, "Savings")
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

    func testDeleteFailureSetsErrorAndIsTracked() async {
        mockGetFavorites.favoritesToReturn = [Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1")]
        mockDeleteFavorite.shouldThrowError = true
        await makeStartedSut(.edit(favoriteId: "fav-1"))

        let ok = await sut.deleteFavorite()

        XCTAssertFalse(ok)
        XCTAssertNotNil(sut.error)
        XCTAssertEqual(analytics.errorEvents.count, 1)
        XCTAssertEqual(analytics.errorEvents.first?.parameters["operation"], "delete")
    }

    func testSaveFailureSetsErrorAndIsTracked() async {
        mockCreateFavorite.shouldThrowError = true
        await makeStartedSut(.create(prefill: AddFavoritePrefill(categoryId: "cat-1")))
        XCTAssertTrue(sut.isFormValid)

        let ok = await sut.saveFavorite()

        XCTAssertFalse(ok)
        XCTAssertNotNil(sut.error)
        XCTAssertEqual(analytics.errorEvents.count, 1)
        XCTAssertEqual(analytics.errorEvents.first?.parameters["operation"], "save")
    }

    func testEditOfAMissingFavoriteNeverSavesANewOne() async {
        await makeFailedSut(.edit(favoriteId: "gone"))
        sut.setCategory(categoryId: "cat-1")
        await waitUntil { self.sut.isFormValid }

        let ok = await sut.saveFavorite()

        XCTAssertFalse(ok)
        XCTAssertTrue(sut.isLoading)
        XCTAssertTrue(mockCreateFavorite.createdFavorites.isEmpty)
    }

    func testEditThatCannotReadTheFavoriteNeverSavesANewOne() async {
        mockGetFavorites.shouldThrowError = true
        await makeFailedSut(.edit(favoriteId: "fav-1"))
        sut.setCategory(categoryId: "cat-1")
        await waitUntil { self.sut.isFormValid }

        let ok = await sut.saveFavorite()

        XCTAssertFalse(ok)
        XCTAssertTrue(sut.isLoading)
        XCTAssertTrue(mockCreateFavorite.createdFavorites.isEmpty)
        XCTAssertEqual(analytics.errorEvents.first?.parameters["operation"], "read")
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
    /// Stands in for the screen's `.task`.
    private var observation: Task<Void, Never>?
    private var mockObserveAccounts: MockObserveAccountsUseCaseForForm!
    private var mockObserveCategories: MockObserveCategoriesUseCaseForForm!
    private var mockCreateFavorite: MockCreateFavoriteUseCase!
    private var mockUpdateFavorite: MockUpdateFavoriteUseCase!
    private var mockDeleteFavorite: MockDeleteFavoriteUseCase!
    private var mockGetFavorites: MockGetFavoritesUseCase!
    private var mockUserDefaults: MockUserDefaultsStorage!
    private var analytics: SpyAnalyticsService!
}

// MARK: - Private Methods

private extension AddFavoriteViewModelTests {
    /// Builds the view model, starts it and waits until it has loaded.
    func makeStartedSut(_ mode: AddFavoriteViewModel.Mode) async {
        sut = makeSut(mode)
        appear()
        await waitUntil { !self.sut.isLoading }
    }

    /// Starts a form whose load fails, and waits until it says so.
    func makeFailedSut(_ mode: AddFavoriteViewModel.Mode) async {
        sut = makeSut(mode)
        appear()
        await waitUntil { self.sut.error != nil }
    }

    func makeSut(_ mode: AddFavoriteViewModel.Mode) -> AddFavoriteViewModel {
        AddFavoriteViewModel(
            deps: AddFavoriteTestDeps(
                createFavoriteUseCase: mockCreateFavorite,
                updateFavoriteUseCase: mockUpdateFavorite,
                deleteFavoriteUseCase: mockDeleteFavorite,
                getFavoritesUseCase: mockGetFavorites,
                userDefaultsStorage: mockUserDefaults,
                observeAccountsUseCase: mockObserveAccounts,
                observeCategoriesUseCase: mockObserveCategories,
                getTransactionsUseCase: StubGetTransactionsUseCase(),
                getRecentTagsUseCase: StubGetRecentTagsUseCase(tags: recentTags),
                getTagsUseCase: StubGetTagsUseCase(tags: allTags),
                analytics: analytics
            ),
            mode: mode
        )
    }

    /// Follows the data as the screen does while it's shown.
    func appear() {
        observation?.cancel()
        observation = Task { [sut] in await sut?.observe() }
    }
}

// MARK: - Helper Mocks

private struct AddFavoriteTestDeps: AddFavoriteViewModelDeps {
    let createFavoriteUseCase: CreateFavoriteUseCase
    let updateFavoriteUseCase: UpdateFavoriteUseCase
    let deleteFavoriteUseCase: DeleteFavoriteUseCase
    let getFavoritesUseCase: GetFavoritesUseCase
    let userDefaultsStorage: UserDefaultsStorageProtocol
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let getTransactionsUseCase: GetTransactionsUseCase
    let getRecentTagsUseCase: GetRecentTagsUseCase
    let getTagsUseCase: GetTagsUseCase
    let analytics: any AnalyticsService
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

    let stream = AsyncStreamStub<[Account]>([])

    // MARK: - Public Methods

    func execute() -> AsyncStream<[Account]> {
        stream.makeStream()
    }

    func send(_ accounts: [Account]) {
        stream.send(accounts)
    }
}

final class MockObserveCategoriesUseCaseForForm: ObserveCategoriesUseCase, @unchecked Sendable {
    // MARK: - Public Variables

    let broadcast = ValueBroadcast<[SpendingCategory]>([])

    // MARK: - Public Methods

    func execute() -> AsyncStream<[SpendingCategory]> {
        broadcast.updates()
    }

    func send(_ categories: [SpendingCategory]) {
        broadcast.send(categories)
    }
}
