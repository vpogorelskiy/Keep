import AccountsApi
import BudgetsApi
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import TransactionsApi

// TODO(KEEP-097): Use the Space's default currency instead.
/// What the month summary reads. `defaultCurrencyCode` is the effective default currency, supplied by
/// Integration: the default chosen in Settings, `defaultCurrencyId`.
public protocol GetBudgetMonthSummaryUseCaseImplDeps {
    var getCategoryTotalsUseCase: GetCategoryTotalsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var defaultCurrencyCode: String { get }
}

/// Reads the month's per-category totals from the store (SQL aggregates) and builds the summary.
public struct GetBudgetMonthSummaryUseCaseImpl: GetBudgetMonthSummaryUseCase {
    public typealias Deps = GetBudgetMonthSummaryUseCaseImplDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.deps = deps
        self.now = now
        self.calendar = calendar
    }

    // MARK: - Public Methods

    public func execute(
        month: Date,
        plan: [BudgetLine]
    ) async throws -> BudgetMonthSummary {
        guard let interval = calendar.dateInterval(of: .month, for: month) else {
            throw BudgetSummaryError.invalidMonth
        }
        // The Overview donut's set: every non-draft transaction (a split's parts each count under their
        // own category), transfers ignored (categoryTotals reads only income and expense).
        let totals = try await deps.getCategoryTotalsUseCase.execute(predicates: [
            .dateInRange(from: interval.start, to: interval.end.addingTimeInterval(-Constants.lastInstant)),
            .isDraft(false)
        ])
        let categories = try await deps.getCategoriesUseCase.execute()
        let accounts = try await deps.getAccountsUseCase.execute()
        let currencies = try await deps.getCurrenciesUseCase.execute()
        let output = BudgetMonthSummaryBuilder(
            plan: plan,
            totals: totals,
            categories: categories,
            accountCurrencies: Dictionary(accounts.map { ($0.id, $0.currencyCode) }) { first, _ in first },
            ratesByCode: Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first },
            currencyCode: deps.defaultCurrencyCode,
            month: month,
            now: now(),
            calendar: calendar
        ).build()
        if !output.missingRateCodes.isEmpty {
            // A missing rate converts 1:1, which must not go unnoticed.
            Logger.shared.error("Budget summary: no exchange rate for \(output.missingRateCodes.sorted()), converted 1:1")
        }
        if !output.orphanLineIds.isEmpty {
            Logger.shared.info("Budget summary: \(output.orphanLineIds.count) line(s) without a category hidden")
        }
        if !plan.isEmpty, !plan.contains(where: { $0.kind == .income }) {
            // Another device deleted the income line (or the plan) mid-sync; shown without expected income.
            Logger.shared.info("Budget summary: the plan has no income line")
        }
        return output.summary
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let now: () -> Date
    private let calendar: Calendar

    // MARK: - Constants

    private enum Constants {
        /// `dateInRange` is inclusive at both ends; stop just before the next month starts.
        static let lastInstant: TimeInterval = 0.001
    }
}

enum BudgetSummaryError: Error {
    case invalidMonth
}
