import CoreDomain
import CoreUtilities
import Foundation

/// What a saved voice draft says, in one line: "2 000 ₽ · Groceries · Card". Siri reads it and the
/// draft notification shows it.
public struct VoiceDraftSummary: Codable, Equatable, Sendable {
    // MARK: - Public Variables

    /// The amount with its currency; `nil` when no amount was understood.
    public let amount: String?
    public let category: String?
    /// The account, or "From → To" for a transfer.
    public let accounts: String?

    /// The parts that are known, joined with " · ".
    public var text: String {
        [amount, category, accounts].compactMap { $0 }.joined(separator: Constants.separator)
    }

    // MARK: - Constructors

    public init(
        amount: String?,
        category: String?,
        accounts: String?
    ) {
        self.amount = amount
        self.category = category
        self.accounts = accounts
    }

    public init(
        transaction: Transaction,
        accounts: [Account],
        categories: [SpendingCategory],
        locale: Locale = .current
    ) {
        let from = accounts.first { $0.id == transaction.fromAccountId }
        let to = accounts.first { $0.id == transaction.toAccountId }
        let primary: (amount: Amount, account: Account?) = transaction.type == .income
            ? (transaction.toAmount, to)
            : (transaction.fromAmount, from)

        self.amount = Self.format(primary.amount, account: primary.account, locale: locale)
        self.category = categories.first { $0.id == transaction.categoryId }?.name
        switch transaction.type {
        case .expense:
            self.accounts = from?.name
        case .income:
            self.accounts = to?.name
        case .transfer:
            let names = [from?.name, to?.name].compactMap { $0 }
            self.accounts = names.isEmpty ? nil : names.joined(separator: Constants.arrow)
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let separator = " · "
        static let arrow = " → "
    }
}

// MARK: - Private Methods

private extension VoiceDraftSummary {
    static func format(
        _ amount: Amount,
        account: Account?,
        locale: Locale
    ) -> String? {
        guard !amount.isZero else { return nil }
        guard let currencyCode = account?.currencyCode else { return amount.plainString() }
        return CurrencyFormatter.format(amount: amount.decimal, currencyCode: currencyCode, locale: locale)
    }
}
