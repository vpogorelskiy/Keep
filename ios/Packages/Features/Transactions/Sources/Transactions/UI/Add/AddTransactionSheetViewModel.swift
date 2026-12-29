#if canImport(SkipFuse)
import SkipFuse
#endif
import Assets
import CoreDomain
import CoreUtilities
import Foundation
import HelpApi
import Observation
import TransactionsApi
import WalletPaymentsApi

/// The services of the sheet, and of the forms and helpers it creates.
public protocol AddTransactionSheetViewModelDeps: TransactionFormDetailsDeps, PlainFormViewModelDeps,
    SplitFormViewModelDeps, TransactionFormLoaderDeps, WalletPaymentQuestionsDeps {
    var appDateFormatter: AppDateFormatter { get }
    var featureTipEvents: any FeatureTipEventReporting { get }
}

/// The Add Transaction sheet's coordinator. It holds the plain form and, while splitting, the split form,
/// decides which one is shown, loads what the sheet was opened to edit and handles the date in the header.
/// What a form shows, validates and saves is in that form's own view model.
@MainActor
@Observable
public final class AddTransactionSheetViewModel {
    public typealias Deps = AddTransactionSheetViewModelDeps

    // MARK: - Public Variables

    enum Content {
        case plain(PlainFormViewModel)
        case split(SplitFormViewModel)
    }

    private(set) var content: Content
    /// Set when the transaction to edit couldn't be loaded; the sheet shows it as a toast and closes.
    private(set) var loadFailureMessage: String?
    let mode: Mode
    let details: TransactionFormDetails
    /// Kept while a split is shown: an abandoned split returns to it.
    let plain: PlainFormViewModel

    var form: any TransactionFormViewModel {
        switch content {
        case .plain(let plain): plain
        case .split(let split): split
        }
    }

    var split: SplitFormViewModel? {
        if case .split(let split) = content { split } else { nil }
    }

    /// Until the accounts, the categories and what the sheet edits are there.
    var isLoading: Bool {
        !isSourceLoaded || !details.hasReceivedLookups
    }

    var canSave: Bool {
        form.canSave && !isLoading && loadFailureMessage == nil
    }

    /// The ↻ in the header; a split can't repeat.
    var repeatButton: PlainFormState.RepeatButton? {
        split == nil ? plain.state.repeatButton : nil
    }

    /// The header's date: "Today", or the date itself.
    var dateText: String {
        let date = details.fields.date
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return Strings.Transactions.today }
        if calendar.isDateInYesterday(date) { return Strings.Transactions.yesterday }
        if calendar.isDateInTomorrow(date) { return Strings.Transactions.tomorrow }
        return deps.appDateFormatter.string(fromDay: date)
    }

    // MARK: - Constructors

    public init(
        deps: Deps,
        mode: Mode = .create()
    ) {
        self.deps = deps
        self.mode = mode
        loader = TransactionFormLoader(deps: deps)
        details = TransactionFormDetails(deps: deps)
        plain = PlainFormViewModel(deps: deps, details: details, mode: mode)
        content = .plain(plain)
    }

    // MARK: - Public Methods

    /// Loads what the form shows, and follows accounts, categories and favorites until the calling task
    /// is cancelled.
    ///
    /// The sheet calls it from `.task`, so it runs again when the sheet comes back from a pushed picker.
    /// Only a load that was cancelled runs again: a finished one would overwrite what the user entered.
    func start() async {
        async let categoriesFollowed: Void = details.observeCategories()
        async let accountsFollowed: Void = details.observeAccounts { [plain] in plain.accountsChanged() }
        async let favoritesFollowed: Void = plain.observeFavorites()
        await details.loadTags()
        await plain.loadCurrencyRates()
        await loadSource()
        _ = await (categoriesFollowed, accountsFollowed, favoritesFollowed)
    }

    func setDate(_ date: Date) {
        details.update { $0.date = date }
    }

    /// Saves the form on screen. A form that couldn't be loaded (already logged and shown) is never saved
    /// over the stored transaction.
    func save() async -> Bool {
        guard loadFailureMessage == nil else { return false }
        let isSplit = split != nil
        guard await form.save() else { return false }
        reportTipEvents(isSplit: isSplit)
        return true
    }

    // MARK: - Apple Pay questions after save

    func cardAccountPromptAfterSave() -> CardAccountPrompt? {
        walletQuestions?.cardPrompt(savedAccountId: details.fields.accountId, accounts: details.accounts)
    }

    /// Asked only for a plain expense: a split has several categories.
    func merchantCategoryPromptAfterSave() async -> MerchantCategoryPrompt? {
        guard case .plain(let plain) = content, plain.type == .expense else { return nil }
        return await walletQuestions?.merchantPrompt(savedCategoryId: plain.categoryId, categories: details.categories)
    }

    func useAccountForCard(_ prompt: CardAccountPrompt) {
        walletQuestions?.useAccountForCard(prompt)
    }

    func rememberCategoryForMerchant(_ prompt: MerchantCategoryPrompt) async {
        await walletQuestions?.rememberCategoryForMerchant(prompt)
    }

    // MARK: - Private Variables

    /// Set for the draft of an Apple Pay payment.
    @ObservationIgnored private var walletQuestions: WalletPaymentQuestions?
    private var isSourceLoaded = false
    private let deps: Deps
    private let loader: TransactionFormLoader
}

// MARK: - TransactionFormContext

extension AddTransactionSheetViewModel: TransactionFormContext {
    public var currentTransactionType: TransactionType { form.type }

    public var newCategoryShortcutType: CategoryType {
        form.type.categoryType ?? .expense
    }

    public func setCategory(categoryId: String?) {
        plain.setCategory(categoryId: categoryId)
    }

    public func setFromAccountId(accountId: String?) {
        form.selectAccount(accountId: accountId)
    }

    public func setToAccountId(accountId: String?) {
        plain.selectToAccount(accountId: accountId)
    }

    /// Replaces the plain form with a split of its entry.
    public func beginSplit() {
        guard split == nil, plain.state.isSplitAvailable else { return }
        showSplit(plain.makeSplitSession(), type: plain.type)
    }
}

// MARK: - Private Methods

private extension AddTransactionSheetViewModel {
    /// A new transaction (plain or split) counts toward the tips; an edit doesn't. Any saved split means
    /// the user found splitting, so its tip never shows again.
    func reportTipEvents(isSplit: Bool) {
        if !mode.isEditing {
            deps.featureTipEvents.report(.transactionSaved)
        }
        if isSplit {
            deps.featureTipEvents.report(.splitSaved)
        }
    }

    func showSplit(
        _ session: SplitSession,
        type: TransactionType,
        groupId: String? = nil
    ) {
        let split = SplitFormViewModel(
            deps: deps,
            session: session,
            type: type,
            details: details,
            mode: mode,
            groupId: groupId
        ) { [weak self] in
            self?.abandonSplit()
        }
        content = .split(split)
    }

    /// Back to the plain form as it was: the split's first input sheet covered it all along.
    func abandonSplit() {
        content = .plain(plain)
    }

    func loadSource() async {
        guard !isSourceLoaded else { return }
        do {
            if let loaded = try await loader.load(mode) {
                show(loaded)
            }
        } catch is CancellationError {
            // The sheet was covered or closed; the next appearance loads it.
            Logger.shared.info("[AddTransactionSheet] Loading the transaction cancelled")
            return
        } catch {
            // The sheet closes with a toast: a half-loaded form must not be saved over the stored transaction.
            Logger.shared.error("Failed to load transaction: \(error)")
            loadFailureMessage = Strings.Common.transactionOpenFailed
        }
        isSourceLoaded = true
    }

    func show(_ loaded: TransactionFormLoader.LoadedForm) {
        if loaded.walletCard != nil || loaded.walletMerchant != nil {
            walletQuestions = WalletPaymentQuestions(
                deps: deps,
                card: loaded.walletCard,
                merchant: loaded.walletMerchant
            )
        }
        switch loaded.source {
        case .plain(let transaction):
            fillDetails(from: transaction, tags: transaction.tags.sorted())
            plain.load(transaction)
        case let .split(merged, breakdown):
            details.update {
                $0.accountId = merged.type == .income ? merged.toAccountId : merged.fromAccountId
                $0.date = merged.date
                $0.description = merged.description ?? ""
                $0.notes = merged.notes ?? ""
                $0.tags = merged.tags
            }
            showSplit(.editing(breakdown), type: merged.type, groupId: merged.id) // a merged split's id is its groupId
        }
    }

    func fillDetails(
        from transaction: CoreDomain.Transaction,
        tags: [String]
    ) {
        details.update {
            $0.accountId = transaction.type == .income ? transaction.toAccountId : transaction.fromAccountId
            $0.date = transaction.date
            // Only an edit keeps the stored description, saved back unchanged; a copy is a new
            // transaction and gets none (ADR 0066).
            $0.description = mode.isEditing ? transaction.description ?? "" : ""
            $0.notes = transaction.notes ?? ""
            $0.tags = tags
        }
    }
}
