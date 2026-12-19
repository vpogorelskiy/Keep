import CoreDomain
import Foundation
import GRDB
@testable import SQLiteStore

/// A deterministic set of ~260 transactions for query tests: every type, four accounts in three
/// currencies, dates in groups of four equal ones, splits, drafts, tags, legacy transfers without a
/// received amount, and descriptions with diacritics and LIKE/FTS special characters. All dates are
/// whole seconds, so they survive the store's millisecond precision unchanged.
enum QueryFixture {
    // MARK: - Public Variables

    static let base = Date(timeIntervalSince1970: 1_790_000_000)
    static let accounts = [
        Account(id: "a0", name: "Main card", type: .bankAccount, currencyCode: "EUR", createdAt: base, updatedAt: base),
        Account(id: "a1", name: "Čarobna kartica", type: .cash, currencyCode: "EUR", createdAt: base, updatedAt: base),
        Account(id: "a2", name: "Dollars", type: .savings, currencyCode: "USD", createdAt: base, updatedAt: base)
        // a3 is referenced by transactions but has no account row: its currency is unknown.
    ]
    static let currencies = ["a0": "EUR", "a1": "EUR", "a2": "USD", "a3": "RSD"]
    static let categories = [
        SpendingCategory(id: "c3", name: "Groceries", type: .expense)
    ]

    static let transactions: [Transaction] = makeTransactions()

    // MARK: - Public Methods

    static func insert(_ transactions: [Transaction], into store: LocalStore) throws {
        try store.writer.write { db in
            for transaction in transactions {
                try TransactionRecord.write(transaction, in: db)
            }
        }
    }

    static func insertReferenceData(into store: LocalStore) throws {
        try store.writer.write { db in
            for account in accounts {
                try AccountRecord.from(account).insert(db)
            }
            for category in categories {
                try CategoryRecord.from(category).insert(db)
            }
        }
    }

    /// Newest first: date, then id, both descending (the store's order).
    static func sorted(_ transactions: [Transaction]) -> [Transaction] {
        transactions.sorted { lhs, rhs in
            lhs.date != rhs.date ? lhs.date > rhs.date : lhs.id > rhs.id
        }
    }

    static func make(
        id: String,
        type: TransactionType = .expense,
        amount: Int64 = 10,
        received: Int64? = nil,
        from: String = "a0",
        to: String = "a1",
        date: Date = base,
        groupId: String? = nil,
        isDraft: Bool = false,
        categoryId: String? = nil
    ) -> Transaction {
        let value = Amount(rawValue: amount * 10_000)
        return Transaction(
            id: id,
            type: type,
            fromAmount: type == .income ? .zero : value,
            toAmount: type == .income ? value : (type == .transfer ? Amount(rawValue: (received ?? amount) * 10_000) : .zero),
            fromAccountId: type == .income ? "" : from,
            toAccountId: type == .expense ? "" : to,
            categoryId: categoryId,
            date: date,
            isDraft: isDraft,
            groupId: groupId,
            createdAt: date,
            updatedAt: date
        )
    }
}

// MARK: - Private Methods

private extension QueryFixture {
    static let descriptions: [String?] = [
        "Café Grand", "Coffee corner", "Lidl", "Ünïcode Straße", "50% off_sale", "Rent \"flat\"", nil
    ]

    static func makeTransactions() -> [Transaction] {
        var result: [Transaction] = []
        for index in 0..<200 {
            let date = base.addingTimeInterval(-Double(index / 4) * 7 * 3_600)
            let id = String(format: "t%03d", index)
            let accountIds = ["a0", "a1", "a2", "a3"]
            let type: TransactionType = index % 10 < 7 ? .expense : (index % 10 < 9 ? .income : .transfer)
            let amount = Amount(rawValue: Int64(index * 37 % 500 + 1) * 10_000)
            var transaction = Transaction(
                id: id,
                type: type,
                fromAmount: type == .income ? .zero : amount,
                toAmount: .zero,
                fromAccountId: type == .income ? "" : accountIds[index % 4],
                toAccountId: "",
                categoryId: index % 13 == 0 ? nil : (type == .income ? "i\(index % 2)" : (type == .expense ? "c\(index % 5)" : nil)),
                description: descriptions[index % descriptions.count],
                notes: index % 6 == 0 ? "note \(index)" : nil,
                date: date,
                tags: index % 5 == 0 ? ["kids", "trip"] : (index % 3 == 0 ? ["trip"] : []),
                isDraft: index % 17 == 0,
                createdAt: date,
                updatedAt: date
            )
            switch type {
            case .income:
                transaction.toAccountId = accountIds[index % 3]
                transaction.toAmount = amount
            case .transfer:
                let target = accountIds[(index + 1) % 4]
                transaction.toAccountId = target
                let sameCurrency = currencies[transaction.fromAccountId] == currencies[target]
                transaction.toAmount = index % 20 == 9 ? .zero : (sameCurrency ? amount : amount + amount)
            case .expense:
                break
            }
            if type == .expense, index % 11 == 0 {
                let parts = (1...2).map { part in
                    Transaction(
                        id: "\(id)-\(part)",
                        type: .expense,
                        fromAmount: Amount(rawValue: Int64(part) * 50_000),
                        fromAccountId: transaction.fromAccountId,
                        categoryId: "c\(part)",
                        description: transaction.description,
                        date: date,
                        tags: transaction.tags,
                        isDraft: transaction.isDraft,
                        groupId: "\(id)-group",
                        createdAt: date,
                        updatedAt: date
                    )
                }
                // A split: its parts stand in for the transaction (ADR 0067).
                result.append(contentsOf: parts)
                continue
            }
            result.append(transaction)
        }
        return result
    }
}
