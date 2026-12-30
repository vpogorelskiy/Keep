import CoreDomain
import Foundation

/// The kind of account a list group holds. Cases are in display order.
enum AccountGroupKind: CaseIterable, Equatable {
    case cashAndBank
    case savingsAndInvestments
    case credit
    case other

    init(_ type: AccountType) {
        switch type {
        case .cash, .bankAccount, .eWallet: self = .cashAndBank
        case .savings, .investment: self = .savingsAndInvestments
        case .creditCard, .loan: self = .credit
        case .other: self = .other
        }
    }

    /// The account types in this group, in the order the type picker lists them.
    var types: [AccountType] {
        AccountType.allCases.filter { AccountGroupKind($0) == self }
    }
}

/// One section of the accounts list: its header title, the accounts in it and their combined balance
/// in the summary currency. The title is the group's name — an account-kind title, an account type
/// name or a currency code, depending on the grouping.
struct AccountGroup: Identifiable, Equatable {
    let title: String
    let accounts: [Account]
    /// Sum of the group's balances, converted to `AccountsSummary.currencyCode`.
    let subtotal: Decimal

    var id: String { title }
}

/// Net worth and the grouped accounts list, all totals in one currency (the default currency).
///
/// Net worth only counts accounts with `isIncludedInTotal`; group subtotals add up every account
/// shown in the group. Assets are the positive balances and liabilities the negative ones, so an
/// overpaid credit card counts as an asset.
struct AccountsSummary: Equatable {
    let currencyCode: String
    let netWorth: Decimal
    let assets: Decimal
    let liabilities: Decimal
    let groups: [AccountGroup]

    /// - Parameters:
    ///   - accounts: the loaded accounts, in store order.
    ///   - grouping: how the sections are grouped; `category` by default. Each group's title is its
    ///     section header, and a group with no accounts is omitted.
    ///   - defaultAccountId: the default account, listed first in its group; the others keep store
    ///     order. `nil` (or an id no account has) keeps store order everywhere.
    ///   - ratesByCode: units of each currency per 1 unit of the default currency
    ///     (`Currency.exchangeRate`). A missing or non-positive rate converts 1:1.
    init(
        accounts: [Account],
        grouping: AccountsGrouping = .category,
        defaultAccountId: String? = nil,
        currencyCode: String,
        ratesByCode: [String: Double]
    ) {
        self.currencyCode = currencyCode

        func converted(_ account: Account) -> Decimal {
            CurrencyConversion.convertExactly(
                account.totalBalance,
                from: account.currencyCode,
                to: currencyCode,
                ratesByCode: ratesByCode
            )
        }

        /// One section: `title` over `accounts`, the default account first; `nil` for a group with no accounts.
        func group(title: String, accounts: [Account]?) -> AccountGroup? {
            guard var accounts, !accounts.isEmpty else { return nil }
            if let index = accounts.firstIndex(where: { $0.id == defaultAccountId }) {
                accounts.insert(accounts.remove(at: index), at: 0)
            }
            return AccountGroup(
                title: title,
                accounts: accounts,
                subtotal: accounts.map(converted).reduce(0, +)
            )
        }

        let included = accounts.filter(\.isIncludedInTotal).map(converted)
        assets = included.filter { $0 > 0 }.reduce(0, +)
        liabilities = included.filter { $0 < 0 }.reduce(0, +)
        netWorth = assets + liabilities

        switch grouping {
        case .category:
            let byKind = Dictionary(grouping: accounts) { AccountGroupKind($0.type) }
            groups = AccountGroupKind.allCases.compactMap { kind in
                group(title: kind.title, accounts: byKind[kind])
            }
        case .type:
            let byType = Dictionary(grouping: accounts) { $0.type }
            groups = AccountType.allCases.compactMap { type in
                group(title: type.displayName, accounts: byType[type])
            }
        case .currency:
            let byCode = Dictionary(grouping: accounts) { $0.currencyCode }
            // A code the currency list doesn't know still gets its section, under the raw code.
            groups = byCode.keys.sorted().compactMap { code in
                group(title: code, accounts: byCode[code])
            }
        }
    }
}
