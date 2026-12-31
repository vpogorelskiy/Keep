import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi
import StorageApi
import TransactionsApi

@MainActor
public protocol ResolveRecurringReminderUseCaseImplDeps {
    var recurringOccurrences: any RecurringOccurrencesRunning { get }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { get }
    var getDraftsUseCase: GetDraftsUseCase { get }
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var analytics: any AnalyticsService { get }
    var documentAvailability: DocumentAvailability { get }
}

/// Looks for the occurrence's draft, else for the transaction with its occurrence id.
///
/// Runs the occurrence generator first, so the occurrence exists also on a cold launch.
@MainActor
public final class ResolveRecurringReminderUseCaseImpl: ResolveRecurringReminderUseCase {
    public typealias Deps = ResolveRecurringReminderUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(reference: RecurrenceReference) async -> RecurringReminderTarget? {
        let name = "Reminder of rule \(reference.ruleId) on \(reference.occurrenceDay)"
        guard isSpaceUsable(for: name) else { return nil }
        let report = await deps.recurringOccurrences.runNow()
        guard !Task.isCancelled else {
            Logger.shared.info("\(Constants.logTag) \(name): cancelled during the generator run")
            return nil
        }
        guard isSpaceUsable(for: name) else { return nil }
        if report.failedOccurrences > 0 || report.skippedSharedRules {
            Logger.shared.info("\(Constants.logTag) \(name): \(report.failedOccurrences) occurrence(s) failed to save, shared rules skipped: \(report.skippedSharedRules)")
        }
        do {
            let target = try await target(of: reference, name: name)
            try Task.checkCancellation()
            return target
        } catch is CancellationError {
            // A newer tap replaced this one: not a failure, and no toast.
            Logger.shared.info("\(Constants.logTag) \(name): cancelled")
            return nil
        } catch {
            Logger.shared.error("\(Constants.logTag) \(name): can't find the occurrence: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .transaction, operation: .read)
            return .unavailable
        }
    }

    // MARK: - Private Variables

    private let deps: Deps

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[RecurringReminderTap]"
    }
}

// MARK: - Private Methods

private extension ResolveRecurringReminderUseCaseImpl {
    /// Whether a tap can open anything.
    ///
    /// While the space can't be opened, the recovery screen covers the app, or a repair of a local file is about to
    /// reopen it.
    func isSpaceUsable(for name: String) -> Bool {
        guard case .unavailable(let reason) = deps.documentAvailability else { return true }
        Logger.shared.info("\(Constants.logTag) \(name) dropped: the space is unavailable (\(reason))")
        return false
    }

    func target(
        of reference: RecurrenceReference,
        name: String
    ) async throws -> RecurringReminderTarget {
        guard let rule = try await deps.getRecurringRulesUseCase.execute(id: reference.ruleId) else {
            Logger.shared.info("\(Constants.logTag) \(name): the rule is gone")
            return .unavailable
        }
        let id = rule.occurrenceId(on: reference.occurrenceDay)
        if try await deps.getDraftsUseCase.execute(id: id) != nil {
            return .draft(id: id)
        }
        if try await !deps.getTransactionsUseCase.execute(ids: [id]).isEmpty {
            return .transaction(id: id)
        }
        Logger.shared.info("\(Constants.logTag) \(name): occurrence \(id) was skipped or deleted, or not created")
        return .unavailable
    }
}
