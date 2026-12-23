import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi

public protocol TransactionFormLoaderDeps {
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var getDraftsUseCase: GetDraftsUseCase { get }
}

/// Loads what the sheet was opened to edit, copy or confirm, and says which form it needs.
@MainActor
final class TransactionFormLoader {
    typealias Deps = TransactionFormLoaderDeps

    // MARK: - Public Variables

    enum Source {
        case plain(CoreDomain.Transaction)
        /// A saved split: its parts merged into one transaction (`Transaction.mergedSplit`: the
        /// `groupId` and the fields the parts share) and one row per part.
        case split(merged: CoreDomain.Transaction, breakdown: SplitBreakdown)
    }

    struct LoadedForm {
        let source: Source
        /// The card and merchant of the Apple Pay payment a draft comes from; nil for anything else.
        var walletCard: String?
        var walletMerchant: String?
    }

    enum LoadError: Error {
        case draftNotFound
    }

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Nil for a new transaction, or when the transaction to edit or copy no longer exists.
    func load(_ mode: AddTransactionSheetViewModel.Mode) async throws -> LoadedForm? {
        switch mode {
        case .create:
            return nil
        case .copy(let id):
            // A split row of the Transactions list passes the split's `groupId`: it is copied as one
            // plain transaction of the split's total (ADR 0067).
            if let transaction = try await transaction(id: id) {
                return LoadedForm(source: .plain(transaction))
            }
            let parts = try await deps.getTransactionsUseCase.execute(predicates: [.groupId(id)])
            return CoreDomain.Transaction.mergedSplit(parts).map { LoadedForm(source: .plain($0)) }
        case .edit(let id):
            // `id` is a transaction's, or a split's `groupId` (the Transactions list's split row).
            if let transaction = try await transaction(id: id) {
                guard let groupId = transaction.groupId else { return LoadedForm(source: .plain(transaction)) }
                return try await split(groupId: groupId).map { LoadedForm(source: $0) }
            }
            return try await split(groupId: id).map { LoadedForm(source: $0) }
        case .editDraft(let id):
            // An old notification can point at a draft that was confirmed or deleted since: close with
            // the "couldn't load" message instead of opening an empty form that would save under its id.
            guard let draft = try await deps.getDraftsUseCase.execute(id: id) else { throw LoadError.draftNotFound }
            return LoadedForm(
                source: .plain(draft.transaction),
                walletCard: draft.walletCard,
                walletMerchant: draft.walletMerchant
            )
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - Private Methods

private extension TransactionFormLoader {
    func transaction(id: String) async throws -> CoreDomain.Transaction? {
        try await deps.getTransactionsUseCase.execute(predicates: [.transactionId(id)]).first
    }

    /// The split `groupId`, from its stored parts; nil when it has none left. Parts saved together
    /// share their type, account, date, tags, description and note; after concurrent edits on two
    /// devices they may not (`Transaction.mergedSplit`).
    func split(groupId: String) async throws -> Source? {
        let parts = try await deps.getTransactionsUseCase.execute(predicates: [.groupId(groupId)])
            .sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
        guard let merged = CoreDomain.Transaction.mergedSplit(parts) else {
            Logger.shared.info("[TransactionFormLoader] Split \(groupId) has no parts")
            return nil
        }
        let rows = parts.map { part in
            SplitPart(id: part.id, categoryId: part.categoryId, amount: part.amount.magnitude, createdAt: part.createdAt)
        }
        let total = rows.reduce(Amount.zero) { $0 + $1.amount }
        return .split(merged: merged, breakdown: SplitBreakdown(total: total, parts: rows))
    }
}
