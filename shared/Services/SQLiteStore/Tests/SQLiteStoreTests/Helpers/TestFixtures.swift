import CoreDomain
import Foundation

// MARK: - Account fixtures

extension Account {
    static func fixture(
        id: String = UUID().uuidString,
        name: String = "Checking",
        type: AccountType = .bankAccount,
        currencyCode: String = "USD",
        initialBalance: Amount = 1_000,
        transactionsBalance: Amount? = nil,
        isIncludedInTotal: Bool = true
    ) -> Account {
        Account(
            id: id,
            name: name,
            type: type,
            currencyCode: currencyCode,
            initialBalance: initialBalance,
            transactionsBalance: transactionsBalance ?? 0,
            isIncludedInTotal: isIncludedInTotal
        )
    }
}

// MARK: - Transaction fixtures

extension Transaction {
    /// Expense fixture. `amount` is stored as a positive magnitude on the from-leg.
    static func expense(
        id: String = UUID().uuidString,
        amount: Amount = 100,
        accountId: String,
        categoryId: String? = nil,
        notes: String? = nil,
        date: Date = Date(),
        isDraft: Bool = false
    ) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: amount.magnitude,
            toAmount: 0,
            fromAccountId: accountId,
            toAccountId: "",
            categoryId: categoryId,
            notes: notes,
            date: date,
            isDraft: isDraft
        )
    }

    /// Income fixture. `amount` is stored as a positive magnitude on the to-leg.
    static func income(
        id: String = UUID().uuidString,
        amount: Amount = 200,
        accountId: String,
        date: Date = Date(),
        isDraft: Bool = false
    ) -> Transaction {
        Transaction(
            id: id,
            type: .income,
            fromAmount: 0,
            toAmount: amount.magnitude,
            fromAccountId: "",
            toAccountId: accountId,
            date: date,
            isDraft: isDraft
        )
    }

    /// Transfer fixture. Both legs are stored as positive magnitudes; `toAmount` may differ
    /// from `amount` for cross-currency transfers.
    static func transfer(
        id: String = UUID().uuidString,
        amount: Amount = 300,
        fromAccountId: String,
        toAccountId: String,
        toAmount: Amount? = nil,
        date: Date = Date(),
        isDraft: Bool = false
    ) -> Transaction {
        Transaction(
            id: id,
            type: .transfer,
            fromAmount: amount.magnitude,
            toAmount: (toAmount ?? amount).magnitude,
            fromAccountId: fromAccountId,
            toAccountId: toAccountId,
            date: date,
            isDraft: isDraft
        )
    }
}
