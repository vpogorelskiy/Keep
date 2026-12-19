import Analytics
@testable import Budgets
import BudgetsApi
import CategoriesApi
import Combine
import CoreDomain
import CurrenciesApi
import Foundation

final class MockBudgetLineRepository: BudgetLineRepository {
    // MARK: - Public Variables

    var budgetLinesPublisher: AnyPublisher<[BudgetLine], Never> { subject.eraseToAnyPublisher() }
    var lines: [BudgetLine] {
        get { subject.value }
        set { subject.send(newValue) }
    }
    private(set) var saveCalls: [(upserts: [BudgetLine], deletedIds: [String])] = []
    var saveError: Error?
    var getError: Error?

    // MARK: - Public Methods

    func getBudgetLines() async throws -> [BudgetLine] {
        if let getError { throw getError }
        return lines
    }

    func saveBudgetLines(
        _ upserts: [BudgetLine],
        deletingIds deletedIds: [String]
    ) async throws {
        if let saveError { throw saveError }
        saveCalls.append((upserts, deletedIds))
        var current = lines.filter { line in !deletedIds.contains(line.id) && !upserts.contains { $0.id == line.id } }
        current += upserts
        lines = current
    }

    func deleteAllBudgetLines() async throws {
        if let saveError { throw saveError }
        lines = []
    }

    // MARK: - Private Variables

    private let subject = CurrentValueSubject<[BudgetLine], Never>([])
}

struct StubGetCategoriesUseCase: GetCategoriesUseCase {
    let categories: [SpendingCategory]
    func execute() async throws -> [SpendingCategory] { categories }
}

struct StubGetCurrenciesUseCase: GetCurrenciesUseCase {
    let currencies: [Currency]
    func execute() async throws -> [Currency] { currencies }
}

struct SilentAnalytics: AnalyticsService {
    func track(_ event: AnalyticsEvent) {}
    func recordError(_ error: Error, metadata: [String: String]) {}
    func setCollectionEnabled(_ enabled: Bool) {}
}

final class SpyAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var events: [AnalyticsEvent] = []

    var errorEvents: [AnalyticsEvent] { events.filter { $0.name == "error_occurred" } }

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(_ error: Error, metadata: [String: String]) {}

    func setCollectionEnabled(_ enabled: Bool) {}
}

@MainActor
struct TestEditorDeps: BudgetPlanEditorViewModelDeps {
    let repository: MockBudgetLineRepository
    var categories: [SpendingCategory] = []
    var currencies: [Currency] = [Currency(id: "USD", name: "Dollar", symbol: "$", country: "US", exchangeRate: 1)]

    var observeBudgetPlanUseCase: ObserveBudgetPlanUseCase { ObserveBudgetPlanUseCaseImpl(repository: repository) }
    var getBudgetPlanUseCase: GetBudgetPlanUseCase { GetBudgetPlanUseCaseImpl(repository: repository) }
    var saveBudgetPlanUseCase: SaveBudgetPlanUseCase { SaveBudgetPlanUseCaseImpl(repository: repository) }
    var deleteBudgetPlanUseCase: DeleteBudgetPlanUseCase { DeleteBudgetPlanUseCaseImpl(repository: repository) }
    var getCategoriesUseCase: GetCategoriesUseCase { StubGetCategoriesUseCase(categories: categories) }
    var getCurrenciesUseCase: GetCurrenciesUseCase { StubGetCurrenciesUseCase(currencies: currencies) }
    var analytics: any AnalyticsService = SilentAnalytics()
    var defaultCurrencyCode: String { "USD" }
}
