#if canImport(SkipFuse)
import SkipFuse
#endif
import Analytics
import AppReview
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import Observation
import TransactionsApi

public protocol SplitFormViewModelDeps {
    var confirmDraftUseCase: ConfirmDraftUseCase { get }
    var deleteDraftUseCase: DeleteDraftUseCase { get }
    var saveGroupTransactionUseCase: SaveGroupTransactionUseCase { get }
    var appReviewService: AppReviewService { get }
    var analytics: any AnalyticsService { get }
}

/// The split form: a receipt total divided over categories.
///
/// It exists only while the sheet splits, and is the type the plain form had. See ``SplitSession`` for
/// how a split starts.
@MainActor
@Observable
final class SplitFormViewModel {
    typealias Deps = SplitFormViewModelDeps

    // MARK: - Public Variables

    private(set) var error: String?
    let details: TransactionFormDetails
    let type: TransactionType

    /// What the form shows, derived from the split and the shared `details`.
    var state: SplitViewState {
        SplitViewStateBuilder(
            categories: details.categories,
            account: details.accountRow,
            currency: details.currency,
            type: type
        ).build(from: session)
    }

    // MARK: - Constructors

    init(
        deps: Deps,
        session: SplitSession,
        type: TransactionType,
        details: TransactionFormDetails,
        mode: AddTransactionSheetViewModel.Mode,
        groupId: String? = nil,
        onAbandon: @escaping () -> Void
    ) {
        self.deps = deps
        self.session = session
        self.type = type
        self.details = details
        self.mode = mode
        self.groupId = groupId
        self.onAbandon = onAbandon
    }

    // MARK: - Public Methods

    // MARK: - Opening the input sheets

    func editTotal() {
        session.editTotal(currencyCode: details.currency)
    }

    func addCategory() {
        session.addPart()
    }

    func editRow(id: String) {
        session.editPart(id: id, currencyCode: details.currency)
    }

    func assignRemaining() {
        session.assignRemaining()
    }

    // MARK: - The open input sheet

    func pressKey(_ key: KeypadKey) {
        session.pressKey(key)
    }

    /// Category picked in Add Category, or in the Assign remaining picker.
    func selectCategory(_ categoryId: String) {
        if case .remainderCategory = session.input {
            session.assignRemaining(categoryId: categoryId)
        } else {
            session.setInputCategory(categoryId)
        }
    }

    /// Done / Add.
    func confirmInput() {
        session.confirmInput(currencyCode: details.currency)
    }

    /// ✕ or swipe-down. On the split's first input it abandons the split.
    func cancelInput() {
        let isAbandoned = session.cancelInput() != nil
        if isAbandoned { onAbandon() }
    }

    // MARK: - Rows and total

    func deleteRow(id: String) {
        session.deletePart(id: id)
    }

    /// "Set total": the total becomes the assigned sum.
    func setTotalToAssigned() {
        session.setTotalToAssigned()
    }

    // MARK: - Private Variables

    private var isSaving = false
    private var session: SplitSession
    private let deps: Deps
    private let mode: AddTransactionSheetViewModel.Mode
    private let groupId: String?
    private let onAbandon: () -> Void
}

// MARK: - TransactionFormViewModel

extension SplitFormViewModel: TransactionFormViewModel {
    var saveTitle: String { Strings.Transactions.formSave }

    var canSave: Bool { isValid && !isSaving }

    func selectAccount(accountId: String?) {
        details.update { $0.accountId = accountId }
    }

    /// Saves the split as one transaction per row sharing a `groupId`, in one batch.
    func save() async -> Bool {
        guard isValid, let accountId = details.fields.accountId else {
            error = Strings.Transactions.formInvalidData
            return false
        }
        error = nil
        isSaving = true
        defer { isSaving = false }

        do {
            // Like a plain confirm, a split from a draft saves its first part under the draft's id,
            // unless that id was deleted before (the document would refuse it): then a fresh one, and
            // once the split is saved the day is skipped.
            var confirmedId: String?
            if let draftId = mode.confirmedDraftId {
                confirmedId = try await deps.confirmDraftUseCase.transactionId(confirmingDraftId: draftId)
            }
            let (groupId, parts) = makeParts(accountId: accountId, confirmedId: confirmedId)
            try await deps.saveGroupTransactionUseCase.execute(groupId: groupId, parts: parts, isEditing: mode.isEditing)
            if let draftId = mode.confirmedDraftId, let confirmedId {
                await deps.confirmDraftUseCase.recordConfirmation(ofDraftId: draftId, savedAs: confirmedId)
                await deleteConfirmedDraft(id: draftId)
            }
            if !mode.isEditing {
                deps.analytics.track(.entityCreated(.transaction, entryMethod: mode.createEntryMethod))
                deps.appReviewService.handleTransactionAdded()
            }
            details.recordUse()
            return true
        } catch {
            Logger.shared.error("Failed to save split transaction: \(error.localizedDescription)")
            self.error = error.localizedDescription
            return false
        }
    }

    func dismissError() {
        error = nil
    }
}

// MARK: - Private Methods

private extension SplitFormViewModel {
    var isValid: Bool {
        session.breakdown.canSave && details.fields.accountId != nil
    }

    /// A split draft is saved as new transactions, so the draft itself goes (confirmed, not skipped). The
    /// split is already saved, so a failed delete must not report a failed save (a retry would save the
    /// split again): the leftover draft can be deleted by hand.
    func deleteConfirmedDraft(id: String) async {
        do {
            try await deps.deleteDraftUseCase.execute(confirmedDraftId: id)
        } catch {
            Logger.shared.error("[SplitForm] Split saved, but can't delete draft \(id): \(error)")
        }
    }

    /// The split's parts under the edited split's `groupId` or a new one. For a confirmed draft the
    /// first part takes `confirmedId` (`ConfirmDraftUseCase.transactionId(confirmingDraftId:)`), usually
    /// a recurring occurrence id, so no device generates that occurrence again.
    func makeParts(
        accountId: String,
        confirmedId: String?
    ) -> (groupId: String, parts: [CoreDomain.Transaction]) {
        let groupId = groupId ?? UUID().uuidString
        let parts = details.makeFormBuilder(type: type, isEditing: mode.isEditing).split(
            session.breakdown,
            accountId: accountId,
            groupId: groupId,
            firstPartId: confirmedId,
            now: Date()
        )
        return (groupId, parts)
    }
}
