import CombineCompat
import CoreUtilities
import Foundation

extension BudgetViewModelDeps {
    /// Calls `reload` (debounced) when anything a month's figures are computed from changes: transactions,
    /// categories, currencies and rates, accounts; until the calling task is cancelled.
    ///
    /// Each source's current value is skipped, so starting doesn't reload. The plan has its own stream. Shared
    /// by the Budget tab and Home's This month card.
    ///
    /// Equal repeats are dropped: loading the month reads the categories, and that read sends them again
    /// (`CategoryRepository.getCategories()` reloads its list), so without it each load triggered the next,
    /// every 300 ms, re-rendering everything that observes categories.
    @MainActor
    func observeMonthDataChanges(_ reload: @escaping @MainActor () -> Void) async {
        let debouncer = Debouncer(delay: MonthDataChangesConstants.debounce, action: reload)
        // TODO(KEEP-134): read transactions themselves once the use case returns a stream.
        // TODO(KEEP-136): same for categories.
        let transactions = observeTransactionsUseCase.execute().updates()
        let categories = observeCategoriesUseCase.execute().updates()
        let currencies = observeCurrenciesUseCase.execute()
        let accounts = observeAccountsUseCase.execute()
        async let transactionChanges: Void = transactions.forEachChange { debouncer.trigger() }
        async let categoryChanges: Void = categories.forEachChange { debouncer.trigger() }
        async let currencyChanges: Void = currencies.forEachChange { debouncer.trigger() }
        async let accountChanges: Void = accounts.forEachChange { debouncer.trigger() }
        _ = await (transactionChanges, categoryChanges, currencyChanges, accountChanges)
        debouncer.cancel()
    }
}

// MARK: - Constants

private enum MonthDataChangesConstants {
    static let debounce: Duration = .milliseconds(300)
}
