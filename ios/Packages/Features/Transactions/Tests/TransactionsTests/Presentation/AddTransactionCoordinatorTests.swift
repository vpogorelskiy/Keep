import CoreDomain
import CurrenciesApi
import Observation
import TagsApi
import TestSupport
import TransactionsApi
import XCTest
@testable import Transactions

/// The sheet's view model as coordinator: which form is shown, that what the sheet reads follows changes
/// inside the forms, and what a pushed picker does to the loads and the followed streams.
@MainActor
final class AddTransactionCoordinatorTests: XCTestCase {
    // MARK: - Public Methods

    func testAChangeInThePlainForm_UpdatesTheSheet() async {
        let sut = await loadedSut()

        XCTAssertTrue(invalidates { _ = sut.canSave } during: { sut.plain.setFromAmount("12") })
        XCTAssertTrue(sut.canSave)
    }

    func testAChangeInTheSplitForm_UpdatesTheSheet() async {
        let sut = await loadedSut()
        sut.plain.setFromAmount("12")
        sut.beginSplit()

        XCTAssertTrue(invalidates { _ = sut.split?.state.input } during: { sut.split?.assignRemaining() })
        XCTAssertEqual(sut.split?.state.input?.kind, .remainderCategory)
    }

    func testTheDate_UpdatesTheSheet_AndTheRepeatStart() async {
        let sut = await loadedSut()
        let date = Date(timeIntervalSince1970: 0)

        XCTAssertTrue(invalidates { _ = sut.dateText } during: { sut.setDate(date) })

        XCTAssertEqual(sut.plain.repeatSheetStart.startDate, date)
    }

    func testOnlyTheFirstInputAbandonsTheSplit() async {
        let sut = await loadedSut()
        sut.plain.setFromAmount("12")
        sut.plain.setCategory(categoryId: "food")

        sut.beginSplit()
        sut.split?.cancelInput()
        XCTAssertNil(sut.split, "The first input was cancelled")

        sut.plain.setCategory(categoryId: nil)
        sut.beginSplit()
        sut.split?.editTotal()
        sut.split?.cancelInput()
        XCTAssertNotNil(sut.split, "A later input only closes")
    }

    func testAnAbandonedSplitFormIsReleased() async {
        let sut = await loadedSut()
        sut.beginSplit()
        weak var split = sut.split

        sut.split?.cancelInput()

        XCTAssertNil(split)
    }

    // MARK: - A picker pushed over the sheet

    func testAnEditCoveredWhileLoading_LoadsOnReturn_WithoutTheFailureToast() async {
        var deps = StubFormDeps()
        let transactions = SuspendedOnceGetTransactionsUseCase(
            transaction: Transaction(id: "tx", type: .expense, fromAmount: 5, fromAccountId: "card")
        )
        deps.getTransactionsUseCase = transactions
        let sut = AddTransactionSheetViewModel(deps: deps, mode: .edit(transactionId: "tx"))
        let firstAppearance = start(sut)
        await waitUntil { transactions.isSuspended }

        firstAppearance.cancel()
        await firstAppearance.value

        XCTAssertNil(sut.loadFailureMessage)
        XCTAssertTrue(sut.isLoading, "An edit that isn't loaded must not be saved")

        start(sut)
        await waitUntil { !sut.isLoading }
        XCTAssertEqual(sut.details.fields.accountId, "card")
        XCTAssertNil(sut.loadFailureMessage)
    }

    func testReturningToALoadedEdit_KeepsWhatTheUserEntered() async {
        let deps = StubFormDeps()
        deps.getTransactions.transactionsToReturn = [
            Transaction(id: "tx", type: .expense, fromAmount: 5, fromAccountId: "card")
        ]
        let sut = AddTransactionSheetViewModel(deps: deps, mode: .edit(transactionId: "tx"))
        let firstAppearance = start(sut)
        await waitUntil { !sut.isLoading }
        sut.plain.setFromAmount("7")

        firstAppearance.cancel()
        await firstAppearance.value
        sut.setFromAccountId(accountId: "new")
        deps.accounts.send([StubFormDeps.cash, StubFormDeps.card, Self.addedInThePicker])
        XCTAssertEqual(sut.details.accounts.count, 2, "The streams stop while the sheet is covered")
        start(sut)
        await waitUntil { sut.details.accounts.count == 3 }

        XCTAssertEqual(sut.details.fields.accountId, "new", "An account added in the picker stays picked")
        guard case .expense(let amount, _) = sut.plain.state.amountType else { return XCTFail("Expected an expense") }
        XCTAssertEqual(amount.value, "7")
        XCTAssertEqual(amount.currency, "GBP")
    }

    func testCancelledTagAndRateLoads_RunAgainOnReturn_AndOnlyThen() async {
        var deps = StubFormDeps()
        let tags = CancelledOnceGetTagsUseCase()
        deps.getTagsUseCase = tags
        deps.currencies.currencies = [
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1),
            Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
        ]
        deps.currencies.error = CancellationError()
        let sut = AddTransactionSheetViewModel(deps: deps)
        let firstAppearance = start(sut)
        await waitUntil { !sut.isLoading }
        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "cash")
        sut.setToAccountId(accountId: "card")
        XCTAssertTrue(sut.details.tagChips.isEmpty)
        XCTAssertNil(sut.plain.state.exchangeRateText)

        firstAppearance.cancel()
        await firstAppearance.value
        deps.currencies.error = nil
        start(sut)
        await waitUntil { sut.plain.state.exchangeRateText != nil }
        XCTAssertEqual(sut.details.tagChips.map(\.value), ["trip"])

        // Both finished: the next appearance reads neither again.
        deps.currencies.currencies = []
        await sut.details.loadTags()
        await sut.plain.loadCurrencyRates()
        XCTAssertEqual(tags.callCount, 2)
        XCTAssertNotNil(sut.plain.state.exchangeRateText)
    }

    func testFavorites_ReachThePickerInTheirOrder_AlsoAfterAReturn() async {
        var deps = StubFormDeps()
        let favorites = MockObserveFavoritesUseCase()
        deps.observeFavoritesUseCase = favorites
        let lunch = Favorite(id: "lunch", accountId: "cash", order: 0)
        let taxi = Favorite(id: "taxi", accountId: "cash", order: 1)
        let rent = Favorite(id: "rent", accountId: "cash", order: 2)
        favorites.send([taxi, lunch])
        let sut = AddTransactionSheetViewModel(deps: deps)
        let firstAppearance = start(sut)
        await waitUntil { sut.makeFavoriteSelectionSheetViewModel().allFavorites.map(\.id) == ["lunch", "taxi"] }

        firstAppearance.cancel()
        await firstAppearance.value
        favorites.send([rent, taxi, lunch])
        start(sut)

        await waitUntil { sut.makeFavoriteSelectionSheetViewModel().allFavorites.map(\.id) == ["lunch", "taxi", "rent"] }
    }
}

// MARK: - Private Methods

private extension AddTransactionCoordinatorTests {
    static let addedInThePicker = Account(
        id: "new",
        name: "New",
        type: .cash,
        currencyCode: "GBP",
        icon: "banknote",
        color: "#0000FF"
    )

    func loadedSut() async -> AddTransactionSheetViewModel {
        let sut = AddTransactionSheetViewModel(deps: StubFormDeps())
        start(sut)
        await waitUntil { !sut.isLoading }
        return sut
    }

    /// Whether `change` invalidates a view that reads `read`.
    func invalidates(
        _ read: () -> Void,
        during change: () -> Void
    ) -> Bool {
        let isInvalidated = Flag()
        withObservationTracking(read) { isInvalidated.value = true }
        change()
        return isInvalidated.value
    }
}

// MARK: - Doubles

private final class Flag: @unchecked Sendable {
    var value = false
}

/// Waits in its first read until the task is cancelled; later reads return `transaction`.
@MainActor
private final class SuspendedOnceGetTransactionsUseCase: GetTransactionsUseCase {
    init(transaction: Transaction) {
        self.transaction = transaction
    }

    private(set) var isSuspended = false

    nonisolated func execute(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        try await read()
    }

    nonisolated func execute(ids: [String]) async throws -> [Transaction] { [] }

    private let transaction: Transaction
}

// MARK: - Private Methods

private extension SuspendedOnceGetTransactionsUseCase {
    func read() async throws -> [Transaction] {
        guard !isSuspended else { return [transaction] }
        isSuspended = true
        // Never elapses: the test cancels the read, which is what it waits for.
        try await Task.sleep(for: .seconds(60))
        return []
    }
}

/// Its first read is cancelled; later reads return one tag.
private final class CancelledOnceGetTagsUseCase: GetTagsUseCase {
    private(set) var callCount = 0

    func execute() async throws -> [TagUsage] {
        callCount += 1
        if callCount == 1 { throw CancellationError() }
        return [TagUsage(name: "trip", count: 1)]
    }
}
