import BudgetsApi
import Combine
import CoreDomain
import CoreUtilities
import Foundation

struct ObserveBudgetPlanUseCaseImpl: ObserveBudgetPlanUseCase {
    // MARK: - Public Variables

    let repository: BudgetLineRepository

    // MARK: - Public Methods

    func execute() -> AnyPublisher<[BudgetLine], Never> {
        // TODO(KEEP-135): return the stream once the view models read it with `for await`.
        AnyPublisher.following { [repository] in repository.budgetLinesUpdates() }
    }
}

struct GetBudgetPlanUseCaseImpl: GetBudgetPlanUseCase {
    // MARK: - Public Variables

    let repository: BudgetLineRepository

    // MARK: - Public Methods

    func execute() async throws -> [BudgetLine] {
        try await repository.getBudgetLines()
    }
}

/// Writes only the lines that changed and deletes the removed ones, in one repository call.
struct SaveBudgetPlanUseCaseImpl: SaveBudgetPlanUseCase {
    // MARK: - Public Variables

    let repository: BudgetLineRepository

    // MARK: - Public Methods

    func execute(
        lines: [BudgetLine],
        previous: [BudgetLine]
    ) async throws {
        let previousById = Dictionary(previous.map { ($0.id, $0) }) { first, _ in first }
        let upserts = lines.filter { previousById[$0.id] != $0 }
        let keptIds = Set(lines.map(\.id))
        let deletedIds = previous.map(\.id).filter { !keptIds.contains($0) }
        guard !upserts.isEmpty || !deletedIds.isEmpty else { return }
        try await repository.saveBudgetLines(upserts, deletingIds: deletedIds)
    }
}

struct DeleteBudgetPlanUseCaseImpl: DeleteBudgetPlanUseCase {
    // MARK: - Public Variables

    let repository: BudgetLineRepository

    // MARK: - Public Methods

    func execute() async throws {
        try await repository.deleteAllBudgetLines()
    }
}
