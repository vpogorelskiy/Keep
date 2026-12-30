import CoreDomain
import Foundation

/// Streams the Space's budget plan (all its lines): the current one first, then every change (ADR 0074).
public protocol ObserveBudgetPlanUseCase {
    func execute() -> AsyncStream<[BudgetLine]>
}

/// The plan as stored now (a read, not the stream's first value, which can still be empty).
public protocol GetBudgetPlanUseCase {
    func execute() async throws -> [BudgetLine]
}

/// Saves an edited plan.
///
/// Writes the lines that changed and deletes the lines the user removed, in one store transaction, then in
/// the document (restore tombstones, save, delete).
public protocol SaveBudgetPlanUseCase {
    /// - Parameters:
    ///   - lines: the plan as edited (income, category lines, everything else).
    ///   - previous: the plan as it was loaded, to find changed and removed lines.
    func execute(
        lines: [BudgetLine],
        previous: [BudgetLine]
    ) async throws
}

/// Deletes the whole plan.
public protocol DeleteBudgetPlanUseCase {
    func execute() async throws
}

/// One month of the budget: spending, income and savings against the plan, per line.
public protocol GetBudgetMonthSummaryUseCase {
    /// - Parameters:
    ///   - month: any date inside the month.
    ///   - plan: the plan lines (empty when there is no plan).
    func execute(
        month: Date,
        plan: [BudgetLine]
    ) async throws -> BudgetMonthSummary
}
