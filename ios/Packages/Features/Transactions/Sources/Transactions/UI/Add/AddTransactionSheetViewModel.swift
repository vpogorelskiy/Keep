import Assets
import Combine
import CoreDomain
import CoreUtilities
import FactoryKit
import Foundation
import HelpApi
import TransactionsApi
import WalletPaymentsApi

public protocol AddTransactionSheetViewModelDeps: TransactionFormDetailsDeps, PlainFormViewModelDeps {
    var walletCardStore: any WalletCardStoring { get }
    var featureTipEvents: any FeatureTipEventReporting { get }
}

/// The Add Transaction sheet's coordinator. It holds the plain form and, while splitting, the split form,
/// decides which one is shown, loads what the sheet was opened to edit and handles the date in the header.
/// What a form shows, validates and saves is in that form's own view model.
@MainActor
public final class AddTransactionSheetViewModel: ObservableObject {
    public typealias Deps = AddTransactionSheetViewModelDeps

    // MARK: - Public Variables

    enum Content {
        case plain(PlainFormViewModel)
        case split(SplitFormViewModel)
    }

    @Published private(set) var content: Content
    @Published private(set) var isLoading = true
    /// Set when the transaction to edit couldn't be loaded; the sheet shows it as a toast and closes.
    @Published private(set) var loadFailureMessage: String?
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
        return appDateFormatter.string(fromDay: date)
    }

    // MARK: - Constructors

    public init(
        deps: Deps,
        mode: Mode = .create()
    ) {
        self.mode = mode
        walletCardStore = deps.walletCardStore
        featureTipEvents = deps.featureTipEvents
        details = TransactionFormDetails(deps: deps)
        plain = PlainFormViewModel(deps: deps, details: details, mode: mode)
        content = .plain(plain)
        forwardChanges()
        Task {
            await details.loadTags()
            await plain.loadCurrencyRates()
            await loadSource()
        }
    }

    // MARK: - Public Methods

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
    private var walletQuestions: WalletPaymentQuestions?
    private var isSourceLoaded = false
    private var cancellables = Set<AnyCancellable>()
    private var splitChanges: AnyCancellable?
    private let loader = TransactionFormLoader()
    private let walletCardStore: any WalletCardStoring
    private let featureTipEvents: any FeatureTipEventReporting

    @Injected(\.appDateFormatter)
    private var appDateFormatter: AppDateFormatter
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
            featureTipEvents.report(.transactionSaved)
        }
        if isSplit {
            featureTipEvents.report(.splitSaved)
        }
    }

    /// Forwards the forms' changes to the sheet.
    ///
    /// SwiftUI doesn't observe an `ObservableObject` inside another one, and the sheet shows values of
    /// the forms and their details: Save, the date, ↻, the error alert and the split's input sheet.
    func forwardChanges() {
        plain.objectWillChange
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
        details.changes
            .sink { [weak self] _ in
                self?.objectWillChange.send()
                self?.finishLoadingIfReady()
            }
            .store(in: &cancellables)
    }

    func showSplit(
        _ session: SplitSession,
        type: TransactionType,
        groupId: String? = nil
    ) {
        let split = SplitFormViewModel(
            session: session,
            type: type,
            details: details,
            mode: mode,
            groupId: groupId
        ) { [weak self] in
            self?.abandonSplit()
        }
        splitChanges = split.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }
        content = .split(split)
    }

    /// Back to the plain form as it was: the split's first input sheet covered it all along.
    func abandonSplit() {
        splitChanges = nil
        content = .plain(plain)
    }

    func loadSource() async {
        do {
            if let loaded = try await loader.load(mode) {
                show(loaded)
            }
        } catch {
            // The sheet closes with a toast: a half-loaded form must not be saved over the stored transaction.
            Logger.shared.error("Failed to load transaction: \(error)")
            loadFailureMessage = Strings.Common.transactionOpenFailed
        }
        isSourceLoaded = true
        finishLoadingIfReady()
    }

    func show(_ loaded: TransactionFormLoader.LoadedForm) {
        if loaded.walletCard != nil || loaded.walletMerchant != nil {
            walletQuestions = WalletPaymentQuestions(
                card: loaded.walletCard,
                merchant: loaded.walletMerchant,
                cardStore: walletCardStore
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

    func finishLoadingIfReady() {
        guard isLoading, isSourceLoaded, details.hasReceivedLookups else { return }
        isLoading = false
    }
}
