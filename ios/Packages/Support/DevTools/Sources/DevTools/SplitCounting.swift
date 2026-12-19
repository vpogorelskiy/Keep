import CoreDomain

/// Counts transactions as the Transactions list shows them: a split once, not once per part.
enum SplitCounting {
    /// Standalone transactions plus one per distinct `groupId`.
    static func listRows(_ transactions: [Transaction]) -> Int {
        let standalone = transactions.filter { $0.groupId == nil }.count
        return standalone + Set(transactions.compactMap(\.groupId)).count
    }
}
