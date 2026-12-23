import Analytics
import AppReview
import Assets
import Combine
import CombineCompat
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import FactoryKit
import FavoritesApi
import Foundation
import RecurringApi
import TransactionsApi

public protocol PlainFormViewModelDeps {
    var observeFavoritesUseCase: ObserveFavoritesUseCase { get }
    var saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase { get }
    var recurringOccurrences: any RecurringOccurrencesRunning { get }
}

/// The plain form: one Expense, Income or Transfer, with favorites and Repeat (`+Repeat`). It lives as
/// long as the sheet, so an abandoned split comes back to it as it was.
@MainActor
final class PlainFormViewModel: ObservableObject {
    typealias Deps = PlainFormViewModelDeps

    // MARK: - Public Variables

    @Published private(set) var state: PlainFormState
    @Published private(set) var error: String?
    private(set) var type: TransactionType = .expense
    private(set) var categoryId: String?
    private(set) var favoriteSelection: FavoriteSelection = .none
    /// Repeat set on the Repeat sheet; nil while Repeat is off. Kept while ↻ is hidden (Transfer), but
    /// only saved for Expense and Income (`isRepeatAvailable`). Edit and Copy always start off.
    var repeatSettings: RepeatSettings?
    /// The message for a save that kept the transaction but couldn't save its repeat, its reminder
    /// setting or its favorite.
    ///
    /// The sheet shows it as a toast as it closes. A repeat failure wins over a favorite one.
    var afterSaveFailureMessage: String?
    let details: TransactionFormDetails
    let mode: AddTransactionSheetViewModel.Mode
    let deps: Deps

    static let rateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = Constants.rateFractionDigits
        return formatter
    }()

    // MARK: - Constructors

    init(
        deps: Deps,
        details: TransactionFormDetails,
        mode: AddTransactionSheetViewModel.Mode
    ) {
        self.deps = deps
        self.details = details
        self.mode = mode
        state = PlainFormState(
            amountType: .expense(
                amount: AccountAmount(value: "", account: details.accountRow, currency: ""),
                category: .empty(placeholder: "")
            ),
            isSplitAvailable: false,
            exchangeRateText: nil,
            isFavorite: false,
            repeatButton: nil
        )
        if case .create(let prefill?) = mode {
            apply(prefill)
        }
        details.changes
            .sink { [weak self] change in self?.detailsChanged(change) }
            .store(in: &cancellables)
        // TODO(KEEP-134): read the stream with `for await`.
        AnyPublisher.following { [deps] in deps.observeFavoritesUseCase.execute() }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] favorites in
                self?.favorites = favorites.sorted { $0.order < $1.order }
            }
            .store(in: &cancellables)
        updateState()
    }

    // MARK: - Public Methods

    // MARK: - Amounts

    /// Edits the selected amount with the keypad. A transfer's `to` amount derived from `from` is a
    /// suggestion: the first digit or separator typed into it replaces it. Delete still edits it.
    func pressKey(_ key: KeypadKey) {
        if selectedAmountSection == .to {
            let replacesDerivedAmount = isToAmountDerived && key != .delete
            setToAmount(AmountInputBuffer.applying(key, to: replacesDerivedAmount ? "" : toAmount))
        } else {
            setFromAmount(AmountInputBuffer.applying(key, to: fromAmount))
        }
    }

    /// Sets the `from` amount; a transfer's `to` amount follows it.
    func setFromAmount(_ newValue: String) {
        fromAmount = TransactionValidation.validatedAmountInput(newValue)
        recalculateToAmount()
        updateState()
    }

    /// Sets the `to` amount by hand; it never changes the `from` amount.
    func setToAmount(_ newValue: String) {
        toAmount = TransactionValidation.validatedAmountInput(newValue)
        isToAmountDerived = false
        updateState()
    }

    /// Selects which amount of a transfer the keypad edits.
    func selectAmountSection(_ section: AmountSection) {
        guard section != selectedAmountSection else { return }
        if section == .to {
            fromAmount = AmountText.tidied(fromAmount, currencyCode: details.currency)
        } else {
            toAmount = AmountText.tidied(toAmount, currencyCode: toCurrency)
        }
        selectedAmountSection = section
        updateState()
    }

    // MARK: - Type, category, To account

    func setType(_ newType: TransactionType) {
        updateType(newType)
        recalculateToAmount()
        updateState()
    }

    func setCategory(categoryId: String?) {
        self.categoryId = categoryId
        updateState()
    }

    func selectToAccount(accountId: String?) {
        toAccountId = accountId
        recalculateToAmount()
        updateState()
    }

    // MARK: - Favorites

    func makeFavoriteSelectionSheetViewModel() -> FavoriteSelectionSheetViewModel {
        FavoriteSelectionSheetViewModel(
            favorites: favorites,
            accounts: details.accounts,
            categories: details.categories,
            selection: favoriteSelection
        ) { [weak self] action in
            switch action {
            case .applyFavorite(let favorite): self?.applyFavorite(favorite)
            case .useName(let name): self?.useName(name)
            case .clearName: self?.clearName()
            }
        }
    }

    func applyFavorite(_ favorite: Favorite) {
        favoriteSelection = .favorite(id: favorite.id)
        updateType(favorite.type)
        // Accounts first: the amount is rounded to the favorite's account currency, not the previous one.
        let accountId = details.resolvedAccountId(favorite.accountId)
        // The favorite's name stays on the favorite: the transaction gets no description (ADR 0066).
        details.update { $0.accountId = accountId }
        toAccountId = details.resolvedAccountId(favorite.toAccountId)
        fromAmount = favorite.amount.map { AmountText.input($0, currencyCode: details.currency) } ?? "0"
        toAmount = ""
        categoryId = favorite.categoryId
        // Favorites store a single amount, so a transfer's `to` amount is derived from it.
        recalculateToAmount()
        if !favorite.tags.isEmpty { details.setTags(favorite.tags) }
        updateState()
    }

    func useName(_ query: String) {
        let name = query.trimmingCharacters(in: .whitespaces)
        favoriteSelection = name.isEmpty ? .none : .newName(name)
        updateState()
    }

    func clearName() {
        favoriteSelection = .none
        updateState()
    }

    /// The split this entry starts: its amount becomes the receipt total, its category the first row.
    func makeSplitSession() -> SplitSession {
        let amount = (TransactionValidation.parsedAmount(fromAmount, currencyCode: details.currency) ?? .zero).magnitude
        return .begin(from: SplitOrigin(fromAmount: fromAmount, categoryId: categoryId), amount: amount)
    }

    /// Fills the form from a stored transaction.
    ///
    /// `details` holds the fields shared with the split form. Stored amounts load unrounded: imported,
    /// voice and Siri amounts may carry more digits than their currency uses, and rounding here would
    /// silently change them on save.
    func load(_ transaction: CoreDomain.Transaction) {
        updateType(transaction.type)
        fromAmount = AmountText.input(transaction.type == .income ? transaction.toAmount : transaction.fromAmount, currencyCode: "")
        toAmount = ""
        toAccountId = details.fields.accountId
        if transaction.type == .transfer {
            toAmount = AmountText.input(transaction.toAmount, currencyCode: "")
            isToAmountDerived = false
            toAccountId = transaction.toAccountId
        }
        categoryId = transaction.categoryId
        updateState()
    }

    func loadCurrencyRates() async {
        do {
            let currencies = try await deps.getCurrenciesUseCase.execute()
            currencyRatesByCode = Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first }
            refreshDerivedToAmount()
            updateState()
        } catch {
            Logger.shared.error("Failed to load currency rates: \(error.localizedDescription)")
        }
    }

    func updateState() {
        state = PlainFormState(
            amountType: makeAmountType(),
            isSplitAvailable: type != .transfer && !mode.isEditing,
            exchangeRateText: exchangeRateText,
            isFavorite: favoriteSelection != .none,
            repeatButton: makeRepeatButton()
        )
    }

    // MARK: - Private Variables

    @Published private var isSaving = false
    private var fromAmount = ""
    private var toAmount = ""
    private var toAccountId: String?
    private var selectedAmountSection: AmountSection = .from
    /// Whether the transfer's `to` amount was derived from `from` (vs. loaded from storage or typed).
    private var isToAmountDerived = true
    private var favorites: [Favorite] = []
    /// Exchange rates by currency code, as "units of currency per 1 default-currency unit".
    private var currencyRatesByCode: [String: Double] = [:]
    private var cancellables = Set<AnyCancellable>()

    @Injected(\.analyticsService)
    private var analytics: any AnalyticsService
    @Injected(\.createTransactionUseCase)
    private var createTransactionUseCase: CreateTransactionUseCase
    @Injected(\.updateTransactionUseCase)
    private var updateTransactionUseCase: UpdateTransactionUseCase
    @Injected(\.confirmDraftUseCase)
    private var confirmDraftUseCase: ConfirmDraftUseCase
    @Injected(\.appReviewService)
    private var appReviewService: AppReviewService

    // MARK: - Constants

    private enum Constants {
        static let rateFractionDigits = 4
    }
}

// MARK: - TransactionFormViewModel

extension PlainFormViewModel: TransactionFormViewModel {
    var saveTitle: String {
        switch type {
        case .expense: Strings.Transactions.formSaveExpense
        case .income: Strings.Transactions.formSaveIncome
        case .transfer: Strings.Transactions.formSaveTransfer
        }
    }

    var canSave: Bool { isValid && !isSaving }

    func selectAccount(accountId: String?) {
        details.update { $0.accountId = accountId }
        recalculateToAmount()
        updateState()
    }

    func save() async -> Bool {
        guard isValid, let accountId = details.fields.accountId else {
            error = Strings.Transactions.formInvalidData
            return false
        }
        error = nil
        isSaving = true
        defer { isSaving = false }

        do {
            afterSaveFailureMessage = nil
            var saved = makeTransaction(accountId: accountId)
            if let repeatSettings, isRepeatAvailable {
                // A new transaction, from Add or Copy, is saved under the occurrence id of its day.
                saved = try await saveWithRepeat(saved, settings: repeatSettings)
                if !mode.isEditing { trackAdded(saved) }
            } else if mode.isEditing {
                try await updateTransactionUseCase.execute(transaction: saved)
            } else {
                if mode.confirmedDraftId != nil {
                    try await confirmDraftUseCase.execute(transaction: saved)
                } else {
                    try await createTransactionUseCase.execute(transaction: saved)
                }
                trackAdded(saved)
            }
            details.recordUse()
            await saveFavorite(from: saved)
            return true
        } catch {
            Logger.shared.error("Failed to save transaction: \(error.localizedDescription)")
            self.error = error.localizedDescription
            return false
        }
    }

    func dismissError() {
        error = nil
    }
}

// MARK: - Private Methods

private extension PlainFormViewModel {
    var toCurrency: String {
        details.currency(ofAccount: toAccountId)
    }

    var isValid: Bool {
        TransactionValidation.isFormValid(
            TransactionValidation.FormInput(
                isDraft: false,
                type: type,
                fromAmount: fromAmount,
                toAmount: toAmount,
                fromAccountId: details.fields.accountId,
                toAccountId: toAccountId,
                fromCurrencyCode: details.currency,
                toCurrencyCode: toCurrency
            )
        )
    }

    /// "1 USD = 0.92 EUR" for a cross-currency transfer once both currencies and rates are known.
    var exchangeRateText: String? {
        let from = details.currency
        let to = toCurrency
        guard type == .transfer, !from.isEmpty, !to.isEmpty, from != to,
              currencyRatesByCode[from] != nil, currencyRatesByCode[to] != nil else { return nil }
        let rate = CurrencyConversion.convertExactly(1, from: from, to: to, ratesByCode: currencyRatesByCode)
        let formattedRate = Self.rateFormatter.string(from: NSDecimalNumber(decimal: rate)) ?? "\(rate)"
        return Strings.Transactions.formExchangeRate(from: from, rate: formattedRate, to: to)
    }

    func detailsChanged(_ change: TransactionFormDetails.Change) {
        if case .accounts = change {
            if !details.accounts.isEmpty, !details.isExistingAccount(toAccountId) {
                toAccountId = details.fields.accountId
            }
            refreshDerivedToAmount()
        }
        updateState()
    }

    func updateType(_ newType: TransactionType) {
        type = newType
        // A category of the other type doesn't carry over; a transfer has none.
        let categoryType = details.categories.first { $0.id == categoryId }?.type
        if newType == .transfer || (categoryType != nil && categoryType != newType.categoryType) {
            categoryId = nil
        }
        selectedAmountSection = .from
    }

    /// Derives a transfer's `to` amount from its `from` amount: 1:1 for the same currency, otherwise
    /// via exchange rates. Called on user edits, so it replaces a `to` amount typed by hand.
    func recalculateToAmount() {
        guard type == .transfer else { return }
        isToAmountDerived = true
        guard let value = TransactionValidation.parsedAmount(fromAmount) else {
            toAmount = ""
            return
        }
        let converted = CurrencyConversion.convertExactly(
            value, from: details.currency, to: toCurrency, ratesByCode: currencyRatesByCode
        )
        toAmount = AmountText.input(
            Amount(converted, fractionDigits: Amount.fractionDigits(currencyCode: toCurrency)),
            currencyCode: toCurrency
        )
    }

    /// Re-derives the `to` amount after accounts or rates load, unless it was stored or typed by hand.
    func refreshDerivedToAmount() {
        if isToAmountDerived { recalculateToAmount() }
    }

    func apply(_ prefill: AddTransactionPrefill) {
        type = prefill.type ?? type
        let accountId: String?
        switch type {
        case .expense:
            accountId = details.resolvedAccountId(prefill.fromAccountId)
        case .income:
            // The form edits the income account as its one account; some prefill sources (favorites,
            // voice input) still pass it as `fromAccountId` instead of `toAccountId`.
            accountId = details.resolvedAccountId(prefill.toAccountId ?? prefill.fromAccountId)
        case .transfer:
            accountId = details.resolvedAccountId(prefill.fromAccountId)
            toAccountId = details.resolvedAccountId(prefill.toAccountId)
        }
        details.update {
            $0.accountId = accountId
            $0.notes = prefill.notes ?? $0.notes
            $0.date = prefill.date ?? $0.date
        }
        if !prefill.tags.isEmpty { details.setTags(prefill.tags) }
        categoryId = prefill.categoryId
        if let amount = prefill.fromAmount {
            fromAmount = AmountText.input(amount, currencyCode: details.currency)
            if mode.isVoiceEntry { fromAmount = AmountText.withCents(fromAmount) }
        }
        if let amount = prefill.toAmount {
            toAmount = AmountText.input(amount, currencyCode: toCurrency)
            isToAmountDerived = false
        } else {
            recalculateToAmount()
        }
    }

    /// One account and amount for Expense/Income, both sides for Transfer.
    func makeAmountType() -> PlainFormState.AmountType {
        let from = AccountAmount(value: fromAmount, account: details.accountRow, currency: details.currency)
        let category = SplitViewStateBuilder.categoryRow(categoryId: categoryId, categories: details.categories)
        switch type {
        case .expense:
            return .expense(amount: from, category: category)
        case .income:
            return .income(amount: from, category: category)
        case .transfer:
            let to = AccountAmount(value: toAmount, account: details.accountRow(accountId: toAccountId), currency: toCurrency)
            return .transfer(from: from, to: to, selected: selectedAmountSection)
        }
    }

    func makeTransaction(accountId: String) -> CoreDomain.Transaction {
        let transactionId: String
        switch mode {
        case .edit(let id), .editDraft(let id): transactionId = id
        case .create, .copy: transactionId = UUID().uuidString
        }
        return details.makeFormBuilder(type: type, isEditing: mode.isEditing).transaction(
            id: transactionId,
            amount: (TransactionValidation.parsedAmount(fromAmount, currencyCode: details.currency) ?? .zero).magnitude,
            toAmount: (TransactionValidation.parsedAmount(toAmount, currencyCode: toCurrency) ?? .zero).magnitude,
            fromAccountId: accountId,
            toAccountId: toAccountId,
            categoryId: categoryId,
            now: Date()
        )
    }

    /// Analytics and app review for a new transaction (not an edit).
    func trackAdded(_ transaction: CoreDomain.Transaction) {
        analytics.track(.entityCreated(.transaction, entryMethod: mode.isCopy ? .copy : mode.createEntryMethod))
        appReviewService.handleTransactionAdded()
    }

    /// Saves the favorite picked or named with the star, once the transaction is saved; nothing without
    /// one. Never matched by description (ADR 0066). A failure leaves the transaction saved and a toast.
    func saveFavorite(from transaction: CoreDomain.Transaction) async {
        let target: FavoriteSaveTarget
        switch favoriteSelection {
        case .none: return
        case .favorite(let id): target = .existing(id: id)
        case .newName(let name): target = .new(name: name)
        }
        do {
            try await deps.saveFavoriteFromTransactionUseCase.execute(transaction: transaction, target: target)
            favoriteSelection = .none
        } catch {
            let operation: AnalyticsOperation
            switch target {
            case .existing: operation = .save
            case .new: operation = .create
            }
            Logger.shared.error("Failed to save the transaction's favorite: \(error.localizedDescription)")
            analytics.trackError(layer: .presentation, error: error, entityType: .favorite, operation: operation)
            if afterSaveFailureMessage == nil {
                afterSaveFailureMessage = Strings.Transactions.formFavoriteSaveFailed
            }
        }
    }
}
