import AccountsApi
import Analytics
@testable import Budgets
import BudgetsApi
import CategoriesApi
import CombineCompat
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import TestSupport
import TransactionsApi

// Doubles for `BudgetViewModelDeps`, shared by the Budget tab's and Home's This month card's tests.

final class StubSummaryUseCase: GetBudgetMonthSummaryUseCase, @unchecked Sendable {
    var error: Error?
    private(set) var months: [Date] = []

    func execute(
        month: Date,
        plan: [BudgetLine]
    ) async throws -> BudgetMonthSummary {
        months.append(month)
        if let error { throw error }
        let monthPlan = plan.isEmpty ? nil : BudgetMonthSummary.Plan(expectedIncome: nil, plannedSpending: 100, leftToSpend: 100, perDay: 10, lines: [])
        return BudgetMonthSummary(currencyCode: "USD", timing: .current(daysLeft: 10, pace: 0.5), spent: 0, incomeReceived: 0, plan: monthPlan)
    }
}

struct SubjectObserveTransactions: ObserveTransactionsUseCase {
    let subject: CurrentValueSubject<[Transaction], Never>
    func execute() -> AnyPublisher<[Transaction], Never> { subject.eraseToAnyPublisher() }
}

struct SubjectObserveCategories: ObserveCategoriesUseCase {
    let subject: CurrentValueSubject<[SpendingCategory], Never>
    func execute() -> AnyPublisher<[SpendingCategory], Never> { subject.eraseToAnyPublisher() }
}

struct StubObserveCurrencies: ObserveCurrenciesUseCase {
    let stream: AsyncStreamStub<[Currency]>
    func execute() -> AsyncStream<[Currency]> { stream.makeStream() }
}

struct StubObserveAccounts: ObserveAccountsUseCase {
    let stream: AsyncStreamStub<[Account]>
    func execute() -> AsyncStream<[Account]> { stream.makeStream() }
}

@MainActor
struct TestBudgetDeps: BudgetViewModelDeps {
    let summary: StubSummaryUseCase
    var analytics: any AnalyticsService = SilentAnalytics()
    let repository = MockBudgetLineRepository()
    let transactions = CurrentValueSubject<[Transaction], Never>([])
    let categories = CurrentValueSubject<[SpendingCategory], Never>([])
    let currencies = AsyncStreamStub<[Currency]>([])
    let accounts = AsyncStreamStub<[Account]>([])
    let appDateFormatter = AppDateFormatter(storage: InMemoryDefaults())

    var observeBudgetPlanUseCase: ObserveBudgetPlanUseCase { ObserveBudgetPlanUseCaseImpl(repository: repository) }
    var getBudgetMonthSummaryUseCase: GetBudgetMonthSummaryUseCase { summary }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { SubjectObserveTransactions(subject: transactions) }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { SubjectObserveCategories(subject: categories) }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { StubObserveCurrencies(stream: currencies) }
    var observeAccountsUseCase: ObserveAccountsUseCase { StubObserveAccounts(stream: accounts) }
}

final class InMemoryDefaults: UserDefaultsStorageProtocol, @unchecked Sendable {
    // MARK: - Public Methods

    func value<T>(forKey key: String) -> T? { storage[key] as? T }
    func set<T>(_ value: T?, forKey key: String) { storage[key] = value }
    func remove(forKey key: String) { storage[key] = nil }

    // MARK: - Private Variables

    private var storage: [String: Any] = [:]
}
