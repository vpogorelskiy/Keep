import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUtilities
import Foundation
import TagsApi
import TransactionsApi
import VoiceInputApi

/// Services `VoiceTransactionDraftCreator` reads the user's data from.
public protocol VoiceTransactionDraftCreatorDeps {
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var getTagsUseCase: GetTagsUseCase { get }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { get }
    var voiceInterpreter: any VoiceTransactionInterpreting { get }
}

/// A draft made from what was said to Siri, with what to tell the user about it.
public struct VoiceDraft: Equatable {
    public let transaction: Transaction
    public let summary: VoiceDraftSummary
    public let parser: AnalyticsVoiceParser

    public init(
        transaction: Transaction,
        summary: VoiceDraftSummary,
        parser: AnalyticsVoiceParser
    ) {
        self.transaction = transaction
        self.summary = summary
        self.parser = parser
    }
}

/// Makes a draft transaction from a sentence, understood the same way as in the voice sheet
/// (`VoiceTransactionInterpreting`: the language model, then the keyword parser). Used by Siri; the
/// caller stores the draft.
public struct VoiceTransactionDraftCreator {
    public typealias Deps = VoiceTransactionDraftCreatorDeps

    /// The intent parameters' values (`VoiceEntryOverrides`).
    public typealias Overrides = VoiceEntryOverrides

    public enum Error: LocalizedError, Equatable {
        case noDefaultAccount

        public var errorDescription: String? {
            switch self {
            case .noDefaultAccount:
                return Strings.VoiceInput.noDefaultAccount
            }
        }
    }

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Interprets `noteText` into a draft transaction with the given `id`. Nothing is saved.
    /// - Throws: ``Error/noDefaultAccount`` when no account was named and there is no default one;
    ///   errors of the use cases.
    public func makeDraft(
        noteText: String,
        overrides: Overrides = Overrides(),
        locale: Locale = .app,
        id: String = UUID().uuidString,
        now: Date = Date()
    ) async throws -> VoiceDraft {
        let context = try await loadContext(locale: locale, now: now, expectedType: overrides.transactionType)
        let accounts = context.accounts
        let categories = context.categories
        let interpretation = await deps.voiceInterpreter.interpret(noteText, context: context)

        let overrideAccountId = overrides.accountName.flatMap { matchId(of: $0, in: accounts.map { ($0.id, $0.name) }) }
        let overrideToAccountId = overrides.toAccountName.flatMap { matchId(of: $0, in: accounts.map { ($0.id, $0.name) }) }
        let overrideCategoryId = overrides.categoryName.flatMap {
            matchId(of: $0, in: categories.map { ($0.id, $0.name) })
        }
        let categoryId = overrideCategoryId ?? interpretation.categoryId
        let type = effectiveType(
            overrides: overrides,
            interpretation: interpretation,
            category: categories.first { $0.id == categoryId }
        )

        let defaultAccount = try await deps.getDefaultAccountUseCase.execute()
        guard let accountId = overrideAccountId ?? interpretation.accountId ?? defaultAccount?.id else {
            throw Error.noDefaultAccount
        }

        let amount = (overrides.amount ?? interpretation.amount ?? .zero).magnitude
        let notes = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        let transaction = makeTransaction(
            id: id,
            type: type,
            amount: amount,
            toAmount: (overrides.toAmount ?? interpretation.toAmount)?.magnitude ?? amount,
            accountId: accountId,
            toAccountId: overrideToAccountId ?? interpretation.toAccountId ?? "",
            categoryId: type == .transfer ? overrideCategoryId : categoryId,
            notes: notes.isEmpty ? nil : Strings.VoiceInput.siriNote(notes),
            date: interpretation.date ?? now,
            tags: interpretation.tags,
            now: now
        )

        return VoiceDraft(
            transaction: transaction,
            summary: VoiceDraftSummary(transaction: transaction, accounts: accounts, categories: categories),
            parser: interpretation.parser
        )
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - Private Types

/// One side of a transaction: what leaves or arrives, and on which account.
private struct Side {
    let amount: Amount
    let accountId: String
}

// MARK: - Private Methods

private extension VoiceTransactionDraftCreator {
    /// The user's accounts and categories (required) and tags (only a hint, so a failure means none).
    func loadContext(
        locale: Locale,
        now: Date,
        expectedType: TransactionType?
    ) async throws -> VoiceInterpretationContext {
        VoiceInterpretationContext(
            accounts: try await deps.getAccountsUseCase.execute(),
            categories: try await deps.getCategoriesUseCase.execute(),
            tags: await deps.getTagsUseCase.namesForMatching(),
            locale: locale,
            now: now,
            expectedType: expectedType
        )
    }

    /// An explicit type wins; otherwise a named category decides (spending on an income category is
    /// income), then what was understood. A transfer stays a transfer: its category isn't a type.
    func effectiveType(
        overrides: Overrides,
        interpretation: VoiceTransactionInterpretation,
        category: SpendingCategory?
    ) -> TransactionType {
        if let type = overrides.transactionType { return type }
        if interpretation.type != .transfer, let category { return category.type.transactionType }
        return interpretation.type
    }

    // swiftlint:disable:next function_parameter_count
    func makeTransaction(
        id: String,
        type: TransactionType,
        amount: Amount,
        toAmount: Amount,
        accountId: String,
        toAccountId: String,
        categoryId: String?,
        notes: String?,
        date: Date,
        tags: [String],
        now: Date
    ) -> Transaction {
        // An expense leaves `accountId`, an income arrives on it, a transfer goes from it to `toAccountId`.
        let from = type == .income ? Side(amount: .zero, accountId: "") : Side(amount: amount, accountId: accountId)
        let to: Side
        switch type {
        case .expense:
            to = Side(amount: .zero, accountId: "")
        case .income:
            to = Side(amount: amount, accountId: accountId)
        case .transfer:
            to = Side(amount: toAmount, accountId: toAccountId)
        }
        return Transaction(
            id: id,
            type: type,
            fromAmount: from.amount,
            toAmount: to.amount,
            fromAccountId: from.accountId,
            toAccountId: to.accountId,
            categoryId: categoryId,
            notes: notes,
            date: date,
            tags: TagName.normalized(tags),
            isDraft: true,
            createdAt: now,
            updatedAt: now
        )
    }

    /// The id whose name appears earliest in `text`: the whole name, or one of its words longer
    /// than two letters (same strategy as `VoiceTransactionParser`).
    func matchId(
        of text: String,
        in candidates: [(id: String, name: String)]
    ) -> String? {
        let lower = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !lower.isEmpty else { return nil }

        var results: [(position: Int, id: String)] = []
        for candidate in candidates {
            let nameLower = candidate.name.lowercased()
            if let range = lower.range(of: nameLower) {
                results.append((lower.distance(from: lower.startIndex, to: range.lowerBound), candidate.id))
                continue
            }
            let positions = nameLower.split(separator: " ")
                .filter { $0.count > 2 }
                .compactMap { word in lower.range(of: word).map { lower.distance(from: lower.startIndex, to: $0.lowerBound) } }
            if let earliest = positions.min() {
                results.append((earliest, candidate.id))
            }
        }
        return results.min { $0.position < $1.position }?.id
    }
}
