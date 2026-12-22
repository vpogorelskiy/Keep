import AccountsApi
import CoreDomain
import CurrenciesApi
import Foundation

/// The demo space: accounts in three currencies, a month of spending with a transfer and a split, two drafts.
enum DemoData {
    // MARK: - Public Variables

    static var currencies: [Currency] {
        [
            Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 1),
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1.08),
            Currency(id: "GBP", name: "British Pound", symbol: "£", country: "GB", exchangeRate: 0.85)
        ]
    }

    static var accounts: [Account] {
        [
            Account(id: "card", name: "Card", type: .bankAccount, currencyCode: "EUR", icon: "card-teal"),
            Account(id: "cash", name: "Cash", type: .cash, currencyCode: "EUR", icon: "cash"),
            Account(id: "savings", name: "Savings", type: .bankAccount, currencyCode: "USD", icon: "money-box"),
            Account(id: "travel", name: "Travel", type: .bankAccount, currencyCode: "GBP", icon: "card-purple")
        ]
    }

    static var categories: [SpendingCategory] {
        [
            SpendingCategory(id: "groceries", name: "Groceries", icon: "grocery-bag"),
            SpendingCategory(id: "coffee", name: "Coffee", icon: "coffee"),
            SpendingCategory(id: "taxi", name: "Taxi", icon: "taxi"),
            SpendingCategory(id: "rent", name: "Rent", icon: "rent"),
            SpendingCategory(id: "home", name: "Household", icon: "household"),
            SpendingCategory(id: "cinema", name: "Cinema", icon: "cinema"),
            SpendingCategory(id: "salary", name: "Salary", icon: "money-bag-pounds", type: .income)
        ]
    }

    static var transactions: [CoreDomain.Transaction] {
        [
            expense("t1", "54.20", "card", "groceries", "Weekly shop", daysAgo: 0),
            expense("t2", "3.80", "cash", "coffee", "Flat white", daysAgo: 0),
            expense("t3", "12.50", "travel", "taxi", "Airport cab", daysAgo: 1),
            CoreDomain.Transaction(
                id: "t4",
                type: .transfer,
                fromAmount: amount("200"),
                toAmount: amount("216"),
                fromAccountId: "card",
                toAccountId: "savings",
                date: date(daysAgo: 1)
            ),
            expense("t5", "31.00", "card", "groceries", "Market", daysAgo: 2, groupId: "split"),
            expense("t6", "18.40", "card", "home", "Market", daysAgo: 2, groupId: "split"),
            CoreDomain.Transaction(
                id: "t7",
                type: .income,
                fromAmount: .zero,
                toAmount: amount("3200"),
                fromAccountId: "",
                toAccountId: "card",
                categoryId: "salary",
                description: "Salary",
                date: date(daysAgo: 3)
            ),
            expense("t8", "950", "card", "rent", "Rent", daysAgo: 4),
            expense("t9", "22.00", "cash", "cinema", "Two tickets", daysAgo: 5)
        ]
    }

    static var drafts: [TransactionDraft] {
        [
            TransactionDraft(
                transaction: expense("d1", "4.50", "cash", "coffee", "Coffee", daysAgo: 0),
                spokenText: "coffee four fifty"
            ),
            TransactionDraft(
                transaction: expense("d2", "27.90", "card", "groceries", "Corner shop", daysAgo: 1),
                spokenText: "",
                walletMerchant: "Corner shop",
                walletCard: "Card"
            )
        ]
    }

    // MARK: - Public Methods

    /// Returns `count` expenses spread over the current month, for measuring scrolling.
    static func manyTransactions(count: Int) -> [CoreDomain.Transaction] {
        let days = Calendar.current.component(.day, from: Date())
        return (0..<count).map { index in
            let category = categories[index % (categories.count - 1)]
            return expense(
                "m\(index)",
                "\(index % 90 + 1).25",
                accounts[index % accounts.count].id,
                category.id,
                "\(category.name) \(index)",
                daysAgo: index % days
            )
        }
    }
}

// MARK: - Private Methods

private extension DemoData {
    static func expense(
        _ id: String,
        _ value: String,
        _ accountId: String,
        _ categoryId: String,
        _ title: String,
        daysAgo: Int,
        groupId: String? = nil
    ) -> CoreDomain.Transaction {
        CoreDomain.Transaction(
            id: id,
            type: .expense,
            fromAmount: amount(value),
            fromAccountId: accountId,
            categoryId: categoryId,
            description: title,
            date: date(daysAgo: daysAgo),
            groupId: groupId
        )
    }

    static func amount(_ value: String) -> Amount {
        Amount(Decimal(string: value) ?? 0)
    }

    static func date(daysAgo: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
    }
}
