import AccountsApi
import CategoriesApi
import CombineCompat
import CoreDomain
import CoreUtilities
import FavoritesApi
import TestSupport
import XCTest
@testable import Favorites

@MainActor
final class FavoritesViewModelTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() {
        super.setUp()
        mockObserveFavorites = MockObserveFavoritesUseCase()
        mockDeleteFavorite = MockDeleteFavoriteUseCase()
        mockUpdateOrder = MockUpdateFavoritesOrderUseCase()
        mockObserveAccounts = MockObserveAccountsUseCaseForVM()
        mockObserveCategories = MockObserveCategoriesUseCaseForVM()
        analytics = SpyAnalyticsService()

        mockObserveAccounts.send([
            Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", icon: "dollarsign.circle", color: "#FF0000")
        ])
        mockObserveCategories.send([
            SpendingCategory(id: "cat-1", name: "Food", icon: "cart")
        ])

        sut = makeSUT()
        appear()
    }

    override func tearDown() {
        observation?.cancel()
        observation = nil
        sut = nil
        mockObserveFavorites = nil
        mockDeleteFavorite = nil
        mockUpdateOrder = nil
        mockObserveAccounts = nil
        mockObserveCategories = nil
        analytics = nil
        super.tearDown()
    }

    // Start

    func testInitDoesNotFollowTheData() async {
        let idle = makeSUT()
        mockObserveFavorites.send([Favorite(id: "fav-1", accountId: "acc-1")])
        await waitUntil { !self.sut.favorites.isEmpty }

        XCTAssertTrue(idle.isLoading)
        XCTAssertTrue(idle.favorites.isEmpty)
    }

    func testLeavingTheScreenEndsTheStreamsAndReturningCatchesUp() async {
        await waitUntil { self.mockObserveFavorites.stream.activeStreamCount == 1 }

        observation?.cancel()
        await waitUntil {
            self.mockObserveFavorites.stream.activeStreamCount == 0 && self.mockObserveAccounts.stream.activeStreamCount == 0
        }
        mockObserveFavorites.send([Favorite(id: "fav-1", accountId: "acc-1")])

        appear()
        await waitUntil { self.sut.favorites.map(\.id) == ["fav-1"] }
    }

    // Observation

    func testFavoritesUpdateOnPublish() async {
        mockObserveFavorites.send([
            Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1", order: 1),
            Favorite(id: "fav-2", accountId: "acc-2", categoryId: "cat-2", order: 0)
        ])

        await waitUntil { self.sut.favorites.count == 2 }

        XCTAssertEqual(sut.favorites.map(\.id), ["fav-2", "fav-1"])
        XCTAssertFalse(sut.isLoading)
    }

    func testGridColumns() {
        XCTAssertEqual(FavoritesViewModel.gridColumns, 3)
    }

    func testIsEditModeDefaultsFalse() {
        XCTAssertFalse(sut.isEditMode)
    }

    // Lookups

    func testCategoryNameReturnsEmptyForUnknownId() {
        XCTAssertEqual(sut.categoryName(for: "unknown"), "")
    }

    func testAccountNameReturnsEmptyForUnknownId() {
        XCTAssertEqual(sut.accountName(for: "unknown"), "")
    }

    func testCategoryAndAccountLookupsUpdateWhenObserveEmits() async {
        mockObserveCategories.send([
            SpendingCategory(id: "c-new", name: "Groceries", icon: "basket")
        ])
        mockObserveAccounts.send([
            Account(id: "a-new", name: "Checking", type: .bankAccount, currencyCode: "USD", icon: "building.columns", color: "#0000FF")
        ])

        await waitUntil { self.sut.categoryName(for: "c-new") == "Groceries" && self.sut.accountName(for: "a-new") == "Checking" }
    }

    func testDuplicateIdsKeepTheFirstInsteadOfCrashing() async {
        mockObserveCategories.send([
            SpendingCategory(id: "dup", name: "First", icon: "cart"),
            SpendingCategory(id: "dup", name: "Second", icon: "cart")
        ])
        mockObserveAccounts.send([
            Account(id: "dup", name: "First", type: .cash, currencyCode: "USD", icon: "wallet", color: "#FF0000"),
            Account(id: "dup", name: "Second", type: .cash, currencyCode: "EUR", icon: "wallet", color: "#00FF00")
        ])

        await waitUntil { self.sut.categoryName(for: "dup") == "First" && self.sut.accountName(for: "dup") == "First" }
    }

    // Delete and reorder

    func testDeleteFavoriteCallsUseCase() async {
        sut.deleteFavorite(id: "fav-1")

        await waitUntil { self.mockDeleteFavorite.deletedIds == ["fav-1"] }
        XCTAssertNil(sut.error)
    }

    func testDeleteFailureSetsErrorAndIsTracked() async {
        mockDeleteFavorite.shouldThrowError = true

        sut.deleteFavorite(id: "fav-1")

        await waitUntil { self.sut.error != nil }
        XCTAssertEqual(analytics.errorEvents.count, 1)
        XCTAssertEqual(analytics.errorEvents.first?.parameters["entity_type"], "favorite")
        XCTAssertEqual(analytics.errorEvents.first?.parameters["operation"], "delete")
    }

    func testFailedReorderPutsTheStoredOrderBackAndIsTracked() async {
        await publishThreeFavorites()
        mockUpdateOrder.shouldThrowError = true

        sut.moveFavorites(from: IndexSet(integer: 0), to: 3)
        XCTAssertEqual(sut.favorites.map(\.id), ["b", "c", "a"], "Shown at once, before the write")

        await waitUntil { self.sut.error != nil }
        XCTAssertEqual(sut.favorites.map(\.id), ["a", "b", "c"])
        XCTAssertEqual(analytics.errorEvents.count, 1)
        XCTAssertEqual(analytics.errorEvents.first?.parameters["operation"], "write")
    }

    func testMoveFavoritesReordersAndPersists() async {
        await publishThreeFavorites()

        sut.moveFavorites(from: IndexSet(integer: 0), to: 3)

        XCTAssertEqual(sut.favorites.map(\.id), ["b", "c", "a"])
        await waitUntil { self.mockUpdateOrder.updatedFavorites.count == 1 }
        XCTAssertEqual(mockUpdateOrder.updatedFavorites.first?.map(\.id), ["b", "c", "a"])
    }

    func testMoveFavoriteEarlierSwapsWithPrevious() async {
        await publishThreeFavorites()

        sut.moveFavoriteEarlier(id: "b")

        XCTAssertEqual(sut.favorites.map(\.id), ["b", "a", "c"])
    }

    func testMoveFavoriteLaterSwapsWithNext() async {
        await publishThreeFavorites()

        sut.moveFavoriteLater(id: "b")

        XCTAssertEqual(sut.favorites.map(\.id), ["a", "c", "b"])
    }

    func testMoveAtTheEdgesDoesNothing() async {
        await publishThreeFavorites()

        sut.moveFavoriteEarlier(id: "a")
        sut.moveFavoriteLater(id: "c")
        sut.moveFavoriteLater(id: "unknown")

        XCTAssertEqual(sut.favorites.map(\.id), ["a", "b", "c"])
        XCTAssertTrue(mockUpdateOrder.updatedFavorites.isEmpty)
    }

    // MARK: - Private Variables

    private var sut: FavoritesViewModel!
    /// Stands in for the screen's `.task`.
    private var observation: Task<Void, Never>?
    private var mockObserveFavorites: MockObserveFavoritesUseCase!
    private var mockDeleteFavorite: MockDeleteFavoriteUseCase!
    private var mockUpdateOrder: MockUpdateFavoritesOrderUseCase!
    private var mockObserveAccounts: MockObserveAccountsUseCaseForVM!
    private var mockObserveCategories: MockObserveCategoriesUseCaseForVM!
    private var analytics: SpyAnalyticsService!
}

// MARK: - Private Methods

private extension FavoritesViewModelTests {
    func makeSUT() -> FavoritesViewModel {
        FavoritesViewModel(
            deps: FavoritesViewModelTestDeps(
                observeFavoritesUseCase: mockObserveFavorites,
                deleteFavoriteUseCase: mockDeleteFavorite,
                updateFavoritesOrderUseCase: mockUpdateOrder,
                observeAccountsUseCase: mockObserveAccounts,
                observeCategoriesUseCase: mockObserveCategories,
                analytics: analytics
            )
        )
    }

    /// Follows the data as the screen does while it's shown.
    func appear() {
        observation?.cancel()
        observation = Task { [sut] in await sut?.observe() }
    }

    /// Publishes favorites "a", "b", "c" in that order and waits for the view model to show them.
    func publishThreeFavorites() async {
        mockObserveFavorites.send([
            Favorite(id: "a", accountId: "acc-1", order: 0),
            Favorite(id: "b", accountId: "acc-1", order: 1),
            Favorite(id: "c", accountId: "acc-1", order: 2)
        ])
        await waitUntil { self.sut.favorites.count == 3 }
    }
}

// MARK: - Helper Mocks

final class MockObserveAccountsUseCaseForVM: ObserveAccountsUseCase, @unchecked Sendable {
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

final class MockObserveCategoriesUseCaseForVM: ObserveCategoriesUseCase, @unchecked Sendable {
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
