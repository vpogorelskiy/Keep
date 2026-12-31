import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi

/// Removes recurring drafts that are no longer due, and what an interrupted scope move or another
/// device's delete leaves behind. Runs inside `RecurringOccurrencesRunner`, serialized with the generator.
@MainActor
struct RecurringDraftReconciler {
    typealias Deps = RecurringOccurrencesRunnerDeps

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    func reconcile(into report: inout RecurringOccurrencesReport) async {
        await deleteLeftoverPrivateCopies(report: &report)
        guard let state = await readState(report: &report) else { return }
        let isDocumentAvailable = deps.isDocumentAvailable
        for draft in state.drafts {
            guard !Task.isCancelled else {
                Logger.shared.info("\(Constants.logTag) Cancelled; the next run goes on")
                report.wasCancelled = true
                return
            }
            guard let reason = await obsoleteReason(of: draft, state: state, isDocumentAvailable: isDocumentAvailable) else {
                continue
            }
            do {
                try await deps.draftRepository.deleteDraft(id: draft.id)
                report.draftsDeleted.append(draft.id)
                Logger.shared.info("\(Constants.logTag) Deleted draft \(draft.id): \(reason)")
            } catch is CancellationError {
                Logger.shared.info("\(Constants.logTag) Cancelled while deleting draft \(draft.id); the next run goes on")
                report.wasCancelled = true
                return
            } catch {
                Logger.shared.error("\(Constants.logTag) Can't delete draft \(draft.id) (\(reason)): \(error)")
                deps.analytics.trackError(layer: .localStore, error: error, entityType: .transaction, operation: .delete)
            }
        }
        if isDocumentAvailable {
            await deleteRemindersOfMissingRules(existing: Set(state.rulesById.keys), report: &report)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[RecurringReconcile]"
    }
}

// MARK: - Private Methods

private extension RecurringDraftReconciler {
    struct State {
        /// Recurring drafts only.
        let drafts: [TransactionDraft]
        let rulesById: [String: RecurringRule]
        /// Ids of drafts that exist as transactions.
        let confirmedIds: Set<String>
    }

    /// A move between scopes interrupted halfway leaves the rule in both tables: shared wins.
    func deleteLeftoverPrivateCopies(report: inout RecurringOccurrencesReport) async {
        do {
            try await deps.recurringRuleRepository.deleteLeftoverPrivateCopies()
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Cancelled before removing leftover private copies; the next run does it")
            report.wasCancelled = true
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't remove leftover private copies of shared rules: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
    }

    func readState(report: inout RecurringOccurrencesReport) async -> State? {
        do {
            let drafts = try await deps.draftRepository.getDrafts().filter { $0.recurrence != nil }
            let rules = try await deps.recurringRuleRepository.getRules()
            let confirmedIds = drafts.isEmpty
                ? []
                : Set(try await deps.getTransactionsUseCase.execute(ids: drafts.map(\.id)).map(\.id))
            return State(
                drafts: drafts,
                rulesById: Dictionary(rules.map { ($0.id, $0) }) { first, _ in first },
                confirmedIds: confirmedIds
            )
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Cancelled while reading drafts, rules or transactions; the next run goes on")
            report.wasCancelled = true
            return nil
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read drafts, rules or transactions; skipped: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .transaction, operation: .read)
            return nil
        }
    }

    /// Why a recurring draft is no longer due; nil while it is.
    func obsoleteReason(
        of draft: TransactionDraft,
        state: State,
        isDocumentAvailable: Bool
    ) async -> String? {
        guard let recurrence = draft.recurrence else { return nil }
        guard let rule = state.rulesById[recurrence.ruleId] else { return "its rule is gone" }
        if state.confirmedIds.contains(draft.id) { return "confirmed" }
        if rule.skippedDates.contains(recurrence.occurrenceDay) { return "its day was skipped" }
        // Tombstones are only known while a document is open; the next run checks again.
        guard isDocumentAvailable else { return nil }
        do {
            return try await deps.isTransactionDeleted(id: draft.id) ? "confirmed, then deleted" : nil
        } catch is CancellationError {
            // The loop stops at its next cancellation check; the draft stays until the next run.
            Logger.shared.info("\(Constants.logTag) Cancelled while checking whether \(draft.id) was deleted; keeping the draft")
            return nil
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't check whether \(draft.id) was deleted; keeping the draft: \(error)")
            deps.analytics.trackError(layer: .automerge, error: error, entityType: .transaction, operation: .read)
            return nil
        }
    }

    /// Reminder settings are this device's; a rule deleted or made private on another device leaves
    /// its row behind. Only while a document is open, so the shared rules are known.
    func deleteRemindersOfMissingRules(
        existing ruleIds: Set<String>,
        report: inout RecurringOccurrencesReport
    ) async {
        do {
            let orphans = try await deps.recurringReminderRepository.getReminders().filter { !ruleIds.contains($0.ruleId) }
            for reminder in orphans {
                try await deps.recurringReminderRepository.deleteReminder(ruleId: reminder.ruleId)
                Logger.shared.info("\(Constants.logTag) Deleted the reminder setting of missing rule \(reminder.ruleId)")
            }
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Cancelled while cleaning up reminder settings; the next run goes on")
            report.wasCancelled = true
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't clean up reminder settings of missing rules: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .recurringRule, operation: .delete)
        }
    }
}
