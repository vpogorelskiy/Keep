import Combine
import Foundation

extension BudgetViewModelDeps {
    /// Fires (debounced, on the main queue) when anything a month's figures are computed from changes:
    /// transactions, categories, currencies and rates, accounts. Each source's current value is
    /// skipped, so subscribing doesn't fire. The plan has its own publisher. Shared by the Budget tab
    /// and Home's This month card, which reload the month on each change.
    ///
    /// Equal re-emissions are dropped: loading the month reads the categories, and that read republishes
    /// them (`CategoryRepository.getCategories()` reloads its published list), so without it each load
    /// triggered the next, every 300 ms, re-rendering everything that observes categories.
    func monthDataChanges() -> AnyPublisher<Void, Never> {
        Publishers.Merge4(
            observeTransactionsUseCase.execute().removeDuplicates().dropFirst().map { _ in () },
            observeCategoriesUseCase.execute().removeDuplicates().dropFirst().map { _ in () },
            observeCurrenciesUseCase.execute().removeDuplicates().dropFirst().map { _ in () },
            observeAccountsUseCase.execute().removeDuplicates().dropFirst().map { _ in () }
        )
        .debounce(for: .milliseconds(MonthDataChangesConstants.debounceMilliseconds), scheduler: DispatchQueue.main)
        .eraseToAnyPublisher()
    }
}

// MARK: - Constants

private enum MonthDataChangesConstants {
    static let debounceMilliseconds = 300
}
