import Analytics
import Assets
import CoreDomain
import Foundation

/// The user's data a transcript is matched against.
public struct VoiceInterpretationContext {
    public let accounts: [Account]
    public let categories: [SpendingCategory]
    public let tags: [String]
    public let locale: Locale
    public let now: Date
    /// The type the user already chose (a Siri shortcut for expenses, income or transfers). When
    /// set it wins over keywords and categories, so a transfer keeps its second account.
    public let expectedType: TransactionType?

    public init(
        accounts: [Account],
        categories: [SpendingCategory],
        tags: [String],
        locale: Locale,
        now: Date = Date(),
        expectedType: TransactionType? = nil
    ) {
        self.accounts = accounts
        self.categories = categories
        self.tags = tags
        self.locale = locale
        self.now = now
        self.expectedType = expectedType
    }
}

/// What was understood from a transcript. Every id and tag exists in the context.
public struct VoiceTransactionInterpretation: Equatable {
    public var type: TransactionType
    public var amount: Amount?
    public var toAmount: Amount?
    public var accountId: String?
    public var toAccountId: String?
    public var categoryId: String?
    public var date: Date?
    public var tags: [String]
    public var transcript: String
    public var parser: AnalyticsVoiceParser

    public init(
        type: TransactionType,
        amount: Amount?,
        toAmount: Amount?,
        accountId: String?,
        toAccountId: String?,
        categoryId: String?,
        date: Date?,
        tags: [String],
        transcript: String,
        parser: AnalyticsVoiceParser
    ) {
        self.type = type
        self.amount = amount
        self.toAmount = toAmount
        self.accountId = accountId
        self.toAccountId = toAccountId
        self.categoryId = categoryId
        self.date = date
        self.tags = tags
        self.transcript = transcript
        self.parser = parser
    }
}

/// Turns a finished transcript into transaction fields. Always returns a result.
public protocol VoiceTransactionInterpreting {
    func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async -> VoiceTransactionInterpretation
}

/// An on-device language model; it may be missing, or not speak the recognition language.
public protocol VoiceLanguageModelInterpreting {
    func isAvailable(for locale: Locale) -> Bool
    func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async throws -> VoiceTransactionInterpretation
}

public extension AddTransactionPrefill {
    /// The filled-in Add Transaction form for a voice entry. Only fields voice recognised are
    /// listed as filled; the default account is used but isn't one of them.
    init(
        interpretation: VoiceTransactionInterpretation,
        defaultAccountId: String?
    ) {
        var filled: Set<Field> = [.note]
        if interpretation.type != .expense { filled.insert(.type) }
        if interpretation.amount != nil { filled.insert(.amount) }
        if interpretation.accountId != nil { filled.insert(.account) }
        if interpretation.toAccountId != nil { filled.insert(.toAccount) }
        if interpretation.categoryId != nil { filled.insert(.category) }
        if interpretation.date != nil { filled.insert(.date) }
        if !interpretation.tags.isEmpty { filled.insert(.tags) }

        self.init(
            fromAccountId: interpretation.accountId ?? defaultAccountId,
            toAccountId: interpretation.toAccountId,
            categoryId: interpretation.categoryId,
            type: interpretation.type,
            notes: interpretation.transcript.isEmpty
                ? interpretation.transcript
                : Strings.VoiceInput.voiceNote(interpretation.transcript),
            fromAmount: interpretation.amount?.magnitude,
            toAmount: interpretation.toAmount?.magnitude,
            date: interpretation.date,
            tags: interpretation.tags,
            source: .voice(filled: filled)
        )
    }
}
