import AccountsApi
import Analytics
@testable import Budgets
import BudgetsApi
import CategoriesApi
import Combine
import CoreDomain
import CurrenciesApi
import Foundation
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

struct StubObserveTransactions: ObserveTransactionsUseCase {
    func execute() -> AnyPublisher<[Transaction], Never> { Just([]).eraseToAnyPublisher() }
}

struct SubjectObserveCategories: ObserveCategoriesUseCase {
    let subject: CurrentValueSubject<[SpendingCategory], Never>
    func execute() -> AnyPublisher<[SpendingCategory], Never> { subject.eraseToAnyPublisher() }
}

struct SubjectObserveCurrencies: ObserveCurrenciesUseCase {
    let subject: CurrentValueSubject<[Currency], Never>
    func execute() -> AnyPublisher<[Currency], Never> { subject.eraseToAnyPublisher() }
}

struct StubObserveAccounts: ObserveAccountsUseCase {
    func execute() -> AnyPublisher<[Account], Never> { Just([]).eraseToAnyPublisher() }
}

@MainActor
struct TestBudgetDeps: BudgetViewModelDeps {
    let summary: StubSummaryUseCase
    var analytics: any AnalyticsService = SilentAnalytics()
    let repository = MockBudgetLineRepository()
    let categories = CurrentValueSubject<[SpendingCategory], Never>([])
    let currencies = CurrentValueSubject<[Currency], Never>([])

    var observeBudgetPlanUseCase: ObserveBudgetPlanUseCase { ObserveBudgetPlanUseCaseImpl(repository: repository) }
    var getBudgetMonthSummaryUseCase: GetBudgetMonthSummaryUseCase { summary }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { StubObserveTransactions() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { SubjectObserveCategories(subject: categories) }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { SubjectObserveCurrencies(subject: currencies) }
    var observeAccountsUseCase: ObserveAccountsUseCase { StubObserveAccounts() }
}
