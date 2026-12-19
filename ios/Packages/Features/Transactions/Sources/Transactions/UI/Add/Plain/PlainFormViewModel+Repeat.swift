import Assets
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi

// MARK: - Repeat

/// The ↻ next to the date: a transaction from Add, Edit or Copy (Expense or Income, not a split) can
/// repeat. The Repeat sheet (Recurring, `RecurringViewsFactory.buildRepeatSheet`) edits a working copy
/// of `repeatSheetStart`; ✓ applies it here, and saving creates the recurring rule with the transaction
/// (`SaveTransactionWithRepeatUseCase`).
extension PlainFormViewModel {
    /// What the Repeat sheet opens on.
    struct RepeatSheetStart: Equatable {
        /// The current settings; nil while Repeat is off (the sheet starts at Monthly).
        let settings: RepeatSettings?
        /// The transaction's date: the schedule's start.
        let startDate: Date
    }

    /// Read when ↻ is tapped, so the sheet edits a copy of the settings and date of that moment.
    var repeatSheetStart: RepeatSheetStart {
        RepeatSheetStart(settings: repeatSettings, startDate: details.fields.date)
    }

    /// Whether ↻ is shown.
    ///
    /// It is for Expense and Income on Add, Edit and Copy, and not for a draft being confirmed, which
    /// already comes from Siri or a rule.
    var isRepeatAvailable: Bool {
        guard type != .transfer else { return false }
        switch mode {
        case .create, .copy, .edit: return true
        case .editDraft: return false
        }
    }

    /// ✓ on the Repeat sheet. Nil (Never) turns Repeat off.
    func applyRepeat(_ settings: RepeatSettings?) {
        repeatSettings = settings
        updateState()
    }

    func makeRepeatButton() -> PlainFormState.RepeatButton? {
        guard isRepeatAvailable else { return nil }
        guard let repeatSettings else { return PlainFormState.RepeatButton(isOn: false, title: nil) }
        return PlainFormState.RepeatButton(
            isOn: true,
            title: RepeatFormatting.frequencyText(repeatSettings.frequency, interval: repeatSettings.interval)
        )
    }

    /// Saves `transaction` with its rule and handles what happened to the repeat.
    ///
    /// - A saved rule generates its due days now.
    /// - A failed rule leaves the transaction saved and a toast to show.
    /// - A failed reminder setting, logged and tracked by the use case, generates too and shows a toast.
    ///
    /// The sheet closes in every case: the transaction and rule are saved, and a second Save would
    /// create another rule.
    ///
    /// - Returns: The transaction as saved. Add and Copy save it under the occurrence id of its day.
    /// - Throws: When the transaction itself can't be saved.
    func saveWithRepeat(
        _ transaction: CoreDomain.Transaction,
        settings: RepeatSettings
    ) async throws -> CoreDomain.Transaction {
        let result = try await deps.saveTransactionWithRepeatUseCase.execute(
            transaction: transaction,
            repeat: settings,
            origin: repeatOrigin
        )
        switch result.repeatOutcome {
        case .saved:
            generateOccurrences()
        case .reminderFailed(let rule, _):
            Logger.shared.info("[PlainForm] Rule \(rule.id) saved without its reminder setting (logged by the use case)")
            generateOccurrences()
            afterSaveFailureMessage = Strings.Common.repeatReminderSaveFailed
        case .ruleFailed:
            afterSaveFailureMessage = Strings.Common.repeatSaveFailed
        case .notApplicable:
            Logger.shared.info("[PlainForm] \(transaction.id) saved without a rule")
        }
        return result.transaction
    }
}

// MARK: - Private Methods

private extension PlainFormViewModel {
    var repeatOrigin: RepeatOrigin {
        switch mode {
        case .create, .editDraft: .add
        case .copy: .copy
        case .edit: .edit
        }
    }

    /// Makes today's occurrence right away instead of at the next trigger.
    ///
    /// A new rule generates from today (Add, Copy) or no earlier than today (Edit), so the only
    /// occurrence that can already be due is today's, for example from a daily rule on an older
    /// transaction.
    func generateOccurrences() {
        let runner = deps.recurringOccurrences
        Task { await runner.runNow() }
    }
}
