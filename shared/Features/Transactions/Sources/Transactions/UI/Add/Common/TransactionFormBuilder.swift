import CoreDomain
import Foundation

/// Builds the transactions the Add Transaction sheet saves from what the form holds. Pure: the sheet's
/// view model passes ids and the time in, so this is tested without it and does no I/O.
struct TransactionFormBuilder {
    // MARK: - Public Variables

    let type: TransactionType
    let date: Date
    let tags: [String]
    let description: String
    let notes: String
    /// The sharing user's name for a new transaction; nil when editing.
    let createdBy: String?

    // MARK: - Public Methods

    /// The plain transaction. The form always edits `amount` and `fromAccountId`; Income stores them on
    /// the `to` side. A Transfer without its own `toAmount` takes `amount`.
    func transaction( // swiftlint:disable:this function_parameter_count
        id: String,
        amount: Amount,
        toAmount: Amount,
        fromAccountId: String,
        toAccountId: String?,
        categoryId: String?,
        now: Date
    ) -> CoreDomain.Transaction {
        let savedFromAmount, savedToAmount: Amount
        let savedFromAccountId, savedToAccountId: String
        switch type {
        case .expense:
            (savedFromAmount, savedToAmount) = (amount, 0)
            (savedFromAccountId, savedToAccountId) = (fromAccountId, "")
        case .income:
            (savedFromAmount, savedToAmount) = (0, amount)
            (savedFromAccountId, savedToAccountId) = ("", fromAccountId)
        case .transfer:
            let effectiveToAmount = toAmount != 0 ? toAmount : amount
            (savedFromAmount, savedToAmount) = (amount, effectiveToAmount)
            (savedFromAccountId, savedToAccountId) = (fromAccountId, toAccountId ?? "")
        }

        return CoreDomain.Transaction(
            id: id,
            type: type,
            fromAmount: savedFromAmount,
            toAmount: savedToAmount,
            fromAccountId: savedFromAccountId,
            toAccountId: savedToAccountId,
            categoryId: type == .transfer ? nil : categoryId,
            description: description.isEmpty ? nil : description,
            notes: notes.isEmpty ? nil : notes,
            date: date,
            tags: tags,
            isDraft: false,
            createdBy: createdBy,
            createdAt: now,
            updatedAt: now
        )
    }

    /// One transaction per row of the split, all with `groupId` (ADR 0067): no record exists for the
    /// split itself. Every part has the form's type, account, date, tags, description and note, so a
    /// part found alone (a category filter, a tag search) still reads as the split.
    /// - Parameters:
    ///   - groupId: the edited split's id, or a new one.
    ///   - firstPartId: the id the first row is saved under instead of its own (a confirmed draft's
    ///     occurrence id, so no device generates that occurrence again); nil to keep the rows' ids.
    func split(
        _ breakdown: SplitBreakdown,
        accountId: String,
        groupId: String,
        firstPartId: String?,
        now: Date
    ) -> [CoreDomain.Transaction] {
        breakdown.parts.enumerated().map { index, part in
            var transaction = splitPart(
                part,
                id: index == 0 ? firstPartId ?? part.id : part.id,
                accountId: accountId,
                now: now
            )
            transaction.groupId = groupId
            return transaction
        }
    }
}

// MARK: - Private Methods

private extension TransactionFormBuilder {
    /// `part` saved under `id`, created at its own creation time (now for a new row), updated now.
    func splitPart(
        _ part: SplitPart,
        id: String,
        accountId: String,
        now: Date
    ) -> CoreDomain.Transaction {
        let isIncome = type == .income
        return CoreDomain.Transaction(
            id: id,
            type: type,
            fromAmount: isIncome ? 0 : part.amount,
            toAmount: isIncome ? part.amount : 0,
            fromAccountId: isIncome ? "" : accountId,
            toAccountId: isIncome ? accountId : "",
            categoryId: part.categoryId,
            description: description.isEmpty ? nil : description,
            notes: notes.isEmpty ? nil : notes,
            date: date,
            tags: tags,
            createdBy: createdBy,
            createdAt: part.createdAt ?? now,
            updatedAt: now
        )
    }
}
