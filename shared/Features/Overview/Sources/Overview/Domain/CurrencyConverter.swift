import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation

/// Converts amounts to the default currency. Converted amounts stay exact decimals so callers can
/// sum them before rounding once.
struct CurrencyConverter {
    // MARK: - Public Variables

    let defaultCurrencyCode: String

    // MARK: - Constructors

    init(
        defaultCurrencyCode: String,
        currencies: [Currency],
        accounts: [Account]
    ) {
        self.defaultCurrencyCode = defaultCurrencyCode
        self.ratesByCode = Dictionary(currencies.map { ($0.id, $0.exchangeRate) }) { first, _ in first }
        self.currencyByAccountId = Dictionary(accounts.map { ($0.id, $0.currencyCode) }) { first, _ in first }
    }

    // MARK: - Public Methods

    /// An amount held in an account, in the default currency (unknown accounts count as default).
    func toDefault(_ amount: Amount, accountId: String) -> Decimal {
        toDefault(amount, currencyCode: currencyByAccountId[accountId] ?? defaultCurrencyCode)
    }

    func toDefault(_ amount: Amount, currencyCode: String) -> Decimal {
        if currencyCode == defaultCurrencyCode { return amount.decimal }
        let rate = ratesByCode[currencyCode] ?? Constants.fallbackRate
        guard rate > 0 else { return amount.decimal }
        return amount.decimal / Decimal(shortest: rate)
    }

    // MARK: - Private Variables

    private let ratesByCode: [String: Double]
    private let currencyByAccountId: [String: String]

    // MARK: - Constants

    private enum Constants {
        static let fallbackRate: Double = 1.0
    }
}
