import AccountsApi
import Assets
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import WalletPaymentsApi

/// What Wallet's transaction trigger passed to the intent, trimmed. The values are text:
/// `amountText` like `580\u{A0}RSD`, `merchant` the terminal's descriptor, `card` the card's name.
public struct WalletPayment: Equatable, Sendable {
    // MARK: - Public Variables

    public let amountText: String
    public let merchant: String
    public let card: String

    /// The run Shortcuts makes when the user taps the shortcut by hand: every value is empty. That's
    /// the setup check, not a payment.
    public var isEmpty: Bool { amountText.isEmpty && merchant.isEmpty && card.isEmpty }

    // MARK: - Constructors

    public init(
        amountText: String?,
        merchant: String?,
        card: String?
    ) {
        self.amountText = Self.trimmed(amountText)
        self.merchant = Self.trimmed(merchant)
        self.card = Self.trimmed(card)
    }
}

// MARK: - Private Methods

private extension WalletPayment {
    static func trimmed(_ value: String?) -> String {
        value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}

/// A payment's draft, with what the notification and analytics need to know about it.
public struct WalletPaymentDraft {
    public let draft: TransactionDraft
    public let account: Account?
    /// The category learned for the merchant, `nil` when there is none or it was deleted.
    public let category: SpendingCategory?
    /// The amount as paid, `nil` when unreadable.
    public let paid: WalletAmount?
    /// Whether the amount was converted into the account's currency.
    public let isConverted: Bool
    public let issues: Set<WalletPaymentIssue>
    /// What Wallet sent, as in the note: "<card>, <amount as paid>, <merchant>".
    public let details: String
}

/// Services `WalletPaymentDraftBuilder` reads the user's data from.
public protocol WalletPaymentDraftBuilderDeps {
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var walletCardStore: any WalletCardStoring { get }
    var merchantCategoryRepository: MerchantCategoryRepository { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    /// The app's default currency, for a symbol that isn't the account's currency.
    var defaultCurrencyCode: String? { get }
}

/// Makes the draft for one Wallet payment. Nothing is saved.
///
/// Account: the card's assigned account, else the default account. Amount: converted into the
/// account's currency at the app's rates when the payment was in another currency. Category: the one
/// learned for the merchant (`MerchantCategory`, ADR 0053) while it exists. The note keeps
/// what Wallet sent: "Apple Pay: <card>, <amount as paid>, <merchant>"; the merchant and the card are
/// also kept as the draft's Wallet fields. The description stays empty: the transaction form reads
/// it as a favorite's name (user, 2026-11-30). A value that can't be used leaves that part of the
/// draft for the user to finish (`WalletPaymentIssue`); the draft is always made, so a payment is
/// never lost.
public struct WalletPaymentDraftBuilder {
    public typealias Deps = WalletPaymentDraftBuilderDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        locale: Locale = .current
    ) {
        self.deps = deps
        self.locale = locale
    }

    // MARK: - Public Methods

    /// Also remembers the payment's card (`WalletCardStoring.record`).
    public func makeDraft(
        for payment: WalletPayment,
        id: String = UUID().uuidString,
        now: Date = Date()
    ) async -> WalletPaymentDraft {
        if !payment.card.isEmpty {
            deps.walletCardStore.record(cardName: payment.card)
        }
        let account = await account(forCard: payment.card)
        let currencies = await currencies()
        let paid = parser.parse(
            payment.amountText,
            candidates: candidates(account: account, currencies: currencies)
        )
        if paid == nil {
            // The raw text is the only clue to a Wallet format the parser doesn't know yet.
            Logger.shared.error("\(Constants.logTag) Amount not recognized; the draft gets none: \"\(payment.amountText)\"")
        }
        let amount = amountOnAccount(paid: paid, account: account, currencies: currencies)
        let category = await learnedCategory(forMerchant: payment.merchant)
        let details = details(of: payment, paid: paid)
        let transaction = Transaction(
            id: id,
            type: .expense,
            fromAmount: amount.value,
            fromAccountId: account?.id ?? "",
            categoryId: category?.id,
            notes: Strings.WalletPayments.note(details),
            date: now,
            isDraft: true,
            createdAt: now,
            updatedAt: now
        )
        let draft = TransactionDraft(
            transaction: transaction,
            spokenText: "",
            walletMerchant: payment.merchant.isEmpty ? nil : payment.merchant,
            walletCard: payment.card.isEmpty ? nil : payment.card,
            createdAt: now
        )
        return WalletPaymentDraft(
            draft: draft,
            account: account,
            category: category,
            paid: paid,
            isConverted: amount.kind == .converted,
            issues: issues(paid: paid, account: account, amount: amount),
            details: details
        )
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let locale: Locale
    private let parser = WalletAmountParser()

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[WalletPaymentDraft]"
        static let noteSeparator = ", "
    }
}

// MARK: - Private Types

/// The draft's amount in the account's currency.
private struct AccountAmount {
    enum Kind: Equatable {
        /// Unreadable: zero.
        case none
        case asPaid
        case converted
        /// No account: as paid, in the payment's currency.
        case withoutAccount
        /// The currencies differ and a rate is missing: zero.
        case noRate
    }

    let value: Amount
    let kind: Kind
}

// MARK: - Private Methods

private extension WalletPaymentDraftBuilder {
    func issues(
        paid: WalletAmount?,
        account: Account?,
        amount: AccountAmount
    ) -> Set<WalletPaymentIssue> {
        var issues = Set<WalletPaymentIssue>()
        if paid == nil { issues.insert(.amountUnreadable) }
        if account == nil { issues.insert(.noAccount) }
        if amount.kind == .noRate { issues.insert(.noRate) }
        return issues
    }

    /// The card's account, else the default account; `nil` when there is none or the accounts can't
    /// be read (e.g. the space file isn't available on a background launch).
    func account(forCard card: String) async -> Account? {
        let accounts: [Account]
        do {
            accounts = try await deps.getAccountsUseCase.execute()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read the accounts; the draft gets none: \(error)")
            return nil
        }
        if !card.isEmpty,
           let assignedId = deps.walletCardStore.assignedAccountId(
               forCard: card,
               existingAccountIds: Set(accounts.map(\.id))
           ),
           let assigned = accounts.first(where: { $0.id == assignedId }) {
            return assigned
        }
        do {
            guard let account = try await deps.getDefaultAccountUseCase.execute() else {
                Logger.shared.error("\(Constants.logTag) No account to put the payment on; the draft gets none")
                return nil
            }
            return account
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read the default account; the draft gets none: \(error)")
            return nil
        }
    }

    /// The expense category learned for `merchant`.
    ///
    /// `nil` without a mapping, when its category was deleted (the mapping comes back with the category) or
    /// isn't an expense one, or when the data can't be read: the user picks one on review.
    ///
    /// A store without any category hasn't been filled from the document yet (a payment logged right
    /// after an update whose migration emptied it, before the app was opened): the mappings aren't there
    /// either, so the draft gets none and the log says why.
    func learnedCategory(forMerchant merchant: String) async -> SpendingCategory? {
        guard !merchant.isEmpty else { return nil }
        do {
            let categories = try await deps.getCategoriesUseCase.execute()
            guard !categories.isEmpty else {
                Logger.shared.info("\(Constants.logTag) No categories in the store yet (not filled from the document); the draft gets none")
                return nil
            }
            guard let mapping = try await deps.merchantCategoryRepository.getMerchantCategory(merchant: merchant) else {
                return nil
            }
            guard let category = categories.first(where: { $0.id == mapping.categoryId && $0.type == .expense }) else {
                Logger.shared.info("\(Constants.logTag) Merchant \(mapping.id) maps to missing category \(mapping.categoryId); the draft gets none")
                return nil
            }
            return category
        } catch is CancellationError {
            // Not a failure: the run was cut short; the draft is still made, without a category.
            Logger.shared.info("\(Constants.logTag) Cancelled while reading the merchant's category; the draft gets none")
            return nil
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read the merchant's category; the draft gets none: \(error)")
            return nil
        }
    }

    /// The currencies with their rates. When they can't be read, a symbol can't be resolved and a
    /// payment in another currency isn't converted (`noRate`), so nothing converts 1:1 unnoticed.
    func currencies() async -> [Currency] {
        do {
            return try await deps.getCurrenciesUseCase.execute()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read the currencies; symbols and conversion unavailable: \(error)")
            return []
        }
    }

    func candidates(
        account: Account?,
        currencies: [Currency]
    ) -> [WalletCurrencyCandidate] {
        let codes = [account?.currencyCode, deps.defaultCurrencyCode].compactMap { $0?.uppercased() }
        var seen = Set<String>()
        return codes.compactMap { code in
            guard seen.insert(code).inserted,
                  let currency = currencies.first(where: { $0.id.uppercased() == code }) else { return nil }
            return WalletCurrencyCandidate(code: code, symbol: currency.symbol)
        }
    }

    func amountOnAccount(
        paid: WalletAmount?,
        account: Account?,
        currencies: [Currency]
    ) -> AccountAmount {
        guard let paid else { return AccountAmount(value: .zero, kind: .none) }
        guard let account else {
            // No account, so no currency to convert into: the user picks the account on review.
            return AccountAmount(value: paid.amount, kind: .withoutAccount)
        }
        let target = account.currencyCode.uppercased()
        guard paid.currencyCode != target else { return AccountAmount(value: paid.amount, kind: .asPaid) }
        let rates = Dictionary(
            currencies.filter(\.hasRate).map { ($0.id.uppercased(), $0.exchangeRate) }
        ) { first, _ in first }
        guard rates[paid.currencyCode] != nil, rates[target] != nil else {
            // Not 1:1: the amount is left for the user, the paid amount is in the note.
            Logger.shared.info("\(Constants.logTag) No rate between \(paid.currencyCode) and \(target); amount left for the user")
            return AccountAmount(value: .zero, kind: .noRate)
        }
        let converted = CurrencyConversion.convertExactly(
            paid.amount,
            from: paid.currencyCode,
            to: target,
            ratesByCode: rates
        )
        return AccountAmount(
            value: Amount(converted, fractionDigits: Amount.fractionDigits(currencyCode: target)),
            kind: .converted
        )
    }

    /// "Apple Pay: <card>, <amount as paid>, <merchant>", leaving out what Wallet didn't send. The
    /// amount is formatted when it could be read, else as Wallet sent it. Problems with the payment
    /// (`WalletPaymentIssue`) are told by the notification, not written here.
    func details(
        of payment: WalletPayment,
        paid: WalletAmount?
    ) -> String {
        let amount = paid.map {
            CurrencyFormatter.format(amount: $0.amount.decimal, currencyCode: $0.currencyCode, locale: locale)
        } ?? payment.amountText
        let parts = [payment.card, amount, payment.merchant].filter { !$0.isEmpty }
        return parts.joined(separator: Constants.noteSeparator)
    }
}
