import Analytics
import Assets
import CoreDomain
import CoreUI
import FavoritesApi
import Foundation
import RecurringApi
@testable import Transactions

/// Drives the whole sheet through its coordinator the way a person does.
///
/// Entries go to the form on screen, and `state` is what the sheet then shows. During a split, the
/// plain form's own fields keep the values it returns to. The tests written when the sheet had one
/// view model use it, so they check the coordinator, both forms and their shared details together.
extension AddTransactionSheetViewModel {
    // MARK: - Public Variables

    static var rateFormatter: NumberFormatter { PlainFormViewModel.rateFormatter }

    struct State {
        let amountType: PlainFormState.AmountType
        let split: SplitViewState?
        let dateValue: Date
        let tags: [TagChipState]
        let notes: String
        let saveTitle: String
        let exchangeRateText: String?
        let isValid: Bool
        let isFavorite: Bool
        let isSplitAvailable: Bool
        let error: String?
        let loadFailureMessage: String?
        let repeatButton: PlainFormState.RepeatButton?
    }

    var state: State {
        State(
            amountType: plain.state.amountType,
            split: split?.state,
            dateValue: details.fields.date,
            tags: details.tagChips,
            notes: details.fields.notes,
            saveTitle: form.saveTitle,
            exchangeRateText: plain.state.exchangeRateText,
            isValid: canSave,
            isFavorite: plain.state.isFavorite,
            isSplitAvailable: split == nil && plain.state.isSplitAvailable,
            error: form.error,
            loadFailureMessage: loadFailureMessage,
            repeatButton: repeatButton
        )
    }

    var tags: [String] { details.fields.tags }
    var description: String { details.fields.description }
    var error: String? { form.error }
    var didFailToLoad: Bool { loadFailureMessage != nil }
    var voiceFilledFields: Set<AddTransactionPrefill.Field> { mode.voiceFilledFields }
    var createEntryMethod: AnalyticsEntryMethod { mode.createEntryMethod }
    var favoriteSelection: FavoriteSelection { plain.favoriteSelection }
    var repeatSettings: RepeatSettings? { plain.repeatSettings }
    var afterSaveFailureMessage: String? { plain.afterSaveFailureMessage }
    var repeatSheetStart: PlainFormViewModel.RepeatSheetStart { plain.repeatSheetStart }

    // MARK: - Public Methods

    func saveTransaction() async -> Bool { await save() }
    func dismissError() { form.dismissError() }

    func setTags(_ tags: [String]) { details.setTags(tags) }
    func setNotes(_ notes: String) { details.update { $0.notes = notes } }

    func setType(_ type: TransactionType) { plain.setType(type) }
    func pressKey(_ key: KeypadKey) { plain.pressKey(key) }
    func setFromAmount(_ amount: String) { plain.setFromAmount(amount) }
    func setToAmount(_ amount: String) { plain.setToAmount(amount) }
    func selectAmountSection(_ section: AmountSection) { plain.selectAmountSection(section) }
    func applyRepeat(_ settings: RepeatSettings?) { plain.applyRepeat(settings) }
    func applyFavorite(_ favorite: Favorite) { plain.applyFavorite(favorite) }
    func useName(_ name: String) { plain.useName(name) }
    func clearName() { plain.clearName() }
    func makeFavoriteSelectionSheetViewModel() -> FavoriteSelectionSheetViewModel { plain.makeFavoriteSelectionSheetViewModel() }

    func editSplitTotal() { split?.editTotal() }
    func addSplitCategory() { split?.addCategory() }
    func editSplitRow(id: String) { split?.editRow(id: id) }
    func deleteSplitRow(id: String) { split?.deleteRow(id: id) }
    func assignSplitRemaining() { split?.assignRemaining() }
    func setSplitTotalToAssigned() { split?.setTotalToAssigned() }
    func pressSplitKey(_ key: KeypadKey) { split?.pressKey(key) }
    func setSplitCategory(_ categoryId: String) { split?.selectCategory(categoryId) }
    func confirmSplitSheet() { split?.confirmInput() }
    func cancelSplitSheet() { split?.cancelInput() }
}
