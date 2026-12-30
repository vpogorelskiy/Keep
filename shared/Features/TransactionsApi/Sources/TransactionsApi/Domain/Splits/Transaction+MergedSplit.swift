import CoreDomain
import Foundation

// MARK: - Merged split

public extension CoreDomain.Transaction {
    /// Returns the parts of one split as a single transaction, or `nil` when there are no parts.
    ///
    /// The result is for showing, editing or copying a split whole, and is never saved (ADR 0067). The
    /// id and `groupId` are the split's `groupId`, the amounts are summed and there is no category.
    ///
    /// A split is saved with the same type, account, date, tags, description and note on every part,
    /// but concurrent edits on two devices can leave parts that disagree. Then the type, account and
    /// date come from the earliest-created part, the description and note are the longest any part
    /// has, and the tags are every tag any part has, so nothing a device added is lost.
    static func mergedSplit(_ parts: [CoreDomain.Transaction]) -> CoreDomain.Transaction? {
        let ordered = parts.sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
        guard let first = ordered.first, let groupId = first.groupId else { return nil }
        return CoreDomain.Transaction(
            id: groupId,
            type: first.type,
            fromAmount: ordered.reduce(.zero) { $0 + $1.fromAmount },
            toAmount: ordered.reduce(.zero) { $0 + $1.toAmount },
            fromAccountId: first.fromAccountId,
            toAccountId: first.toAccountId,
            categoryId: nil,
            description: longestText(ordered.map(\.description)),
            notes: longestText(ordered.map(\.notes)),
            date: first.date,
            tags: TagName.normalized(ordered.flatMap(\.tags)).sorted(),
            isDraft: false,
            createdBy: first.createdBy,
            groupId: groupId,
            createdAt: first.createdAt,
            updatedAt: ordered.map(\.updatedAt).max() ?? first.updatedAt
        )
    }

    /// Returns the longest non-empty value, counted in characters, or the first one on a tie.
    ///
    /// The result is `nil` when every value is `nil` or empty. A split's description and note follow
    /// this rule when its parts disagree.
    static func longestText(_ values: [String?]) -> String? {
        values.reduce(nil) { best, value in
            guard let value, !value.isEmpty else { return best }
            guard let best else { return value }
            return value.count > best.count ? value : best
        }
    }
}
