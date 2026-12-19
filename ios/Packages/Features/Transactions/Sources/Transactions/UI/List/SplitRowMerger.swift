import CoreDomain
import Foundation
import TransactionsApi

/// One row of the Transactions list: a transaction, or the parts of a split merged into one.
struct TransactionListItem: Equatable {
    // MARK: - Public Variables

    /// The transaction, or for a split row `Transaction.mergedSplit` of its parts.
    let transaction: CoreDomain.Transaction
    let isSplit: Bool
}

/// Turns the transactions the list fetched into its rows.
///
/// A split is stored as its parts (ADR 0067). The list shows them as one row with their total, unless
/// only some of them are listed.
///
/// Parts merge when they share the `groupId`, the day, the type and the accounts. The form writes those
/// the same on every part; parts that disagree after concurrent edits on two devices become a row each,
/// and editing either one saves the whole split consistent again. The first row of a split has the
/// `groupId` as its id; another row of the same split takes its earliest part's id, so ids stay unique.
enum SplitRowMerger {
    // MARK: - Public Methods

    /// - Parameters:
    ///   - transactions: What the list fetched, in its order.
    ///   - completeCounts: How many of each split's parts the unfiltered list holds, when
    ///     `transactions` is a subset of it, as in search results where an amount can match one part
    ///     only. A split with fewer parts here stays as individual rows, so a row never shows part of a
    ///     split as its total. `nil` means `transactions` always holds whole splits.
    ///   - calendar: The calendar that decides the day.
    static func items(
        _ transactions: [CoreDomain.Transaction],
        completeCounts: [String: Int]?,
        calendar: Calendar
    ) -> [TransactionListItem] {
        let partCounts = Self.partCounts(transactions)
        var partsByKey: [MergeKey: [CoreDomain.Transaction]] = [:]
        var items: [Slot] = []
        for transaction in transactions {
            guard let groupId = transaction.groupId,
                  completeCounts.map({ $0[groupId] == partCounts[groupId] }) ?? true else {
                items.append(.single(transaction))
                continue
            }
            let key = MergeKey(transaction, groupId: groupId, calendar: calendar)
            if partsByKey[key] == nil {
                items.append(.split(key))
            }
            partsByKey[key, default: []].append(transaction)
        }

        var groupsWithRow = Set<String>()
        return items.compactMap { slot in
            switch slot {
            case .single(let transaction):
                return TransactionListItem(transaction: transaction, isSplit: false)
            case .split(let key):
                let parts = partsByKey[key] ?? []
                guard var merged = CoreDomain.Transaction.mergedSplit(parts) else { return nil }
                if !groupsWithRow.insert(key.groupId).inserted, let earliest = Self.earliest(parts) {
                    merged = merged.withId(earliest.id)
                }
                return TransactionListItem(transaction: merged, isSplit: true)
            }
        }
    }

    /// How many parts of each split `transactions` holds.
    static func partCounts(_ transactions: [CoreDomain.Transaction]) -> [String: Int] {
        transactions.reduce(into: [:]) { counts, transaction in
            if let groupId = transaction.groupId {
                counts[groupId, default: 0] += 1
            }
        }
    }
}

// MARK: - Private Methods

private extension SplitRowMerger {
    struct MergeKey: Hashable {
        let groupId: String
        let day: Date
        let type: TransactionType
        let fromAccountId: String
        let toAccountId: String

        init(
            _ transaction: CoreDomain.Transaction,
            groupId: String,
            calendar: Calendar
        ) {
            self.groupId = groupId
            day = calendar.startOfDay(for: transaction.date)
            type = transaction.type
            fromAccountId = transaction.fromAccountId
            toAccountId = transaction.toAccountId
        }
    }

    enum Slot {
        case single(CoreDomain.Transaction)
        case split(MergeKey)
    }

    static func earliest(_ parts: [CoreDomain.Transaction]) -> CoreDomain.Transaction? {
        parts.min { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
    }
}
