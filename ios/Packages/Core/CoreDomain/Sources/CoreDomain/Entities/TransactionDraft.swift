import Foundation

/// A transaction someone still has to review.
///
/// Siri saved it, an Apple Pay payment was logged, or a recurring rule fell due; the user confirms or deletes
/// it.
///
/// Drafts are personal and temporary, so they live only on this device and never reach the shared
/// document (ADR 0037). They belong to the space file they were made in and are deleted when another
/// file is opened.
public struct TransactionDraft: Identifiable, Equatable {
    // MARK: - Public Variables

    public let id: String
    /// The transaction it becomes when confirmed, with the draft's id. Its `isDraft` is always `true`
    /// here and isn't read; confirming saves it with `false`.
    public private(set) var transaction: Transaction
    /// What was said, as heard.
    public var spokenText: String
    /// Set until the spoken text has been interpreted into `transaction`: what the interpreter
    /// needs to finish (owned by the voice input feature). `nil` once the draft is complete.
    public var pendingInterpretation: Data?
    /// Set for an occurrence of a recurring rule: its id is then the occurrence id (`OccurrenceID`).
    ///
    /// Nil for Siri drafts.
    public let recurrence: RecurrenceReference?
    /// The merchant of an Apple Pay payment, as Wallet sent it.
    ///
    /// It is kept even if the description is edited, so the merchant's category can be learned from it. `nil`
    /// for other drafts.
    public let walletMerchant: String?
    /// For an Apple Pay payment: the card's name as Wallet sent it. Nil for other drafts.
    public let walletCard: String?
    public let createdAt: Date

    public var needsInterpretation: Bool { pendingInterpretation != nil }

    // MARK: - Constructors

    public init(
        transaction: Transaction,
        spokenText: String,
        pendingInterpretation: Data? = nil,
        recurrence: RecurrenceReference? = nil,
        walletMerchant: String? = nil,
        walletCard: String? = nil,
        createdAt: Date = Date()
    ) {
        var transaction = transaction
        transaction.isDraft = true
        self.id = transaction.id
        self.transaction = transaction
        self.spokenText = spokenText
        self.pendingInterpretation = pendingInterpretation
        self.recurrence = recurrence
        self.walletMerchant = walletMerchant
        self.walletCard = walletCard
        self.createdAt = createdAt
    }

    // MARK: - Public Methods

    /// Replaces the transaction, keeping the draft's id (a transaction with another id is ignored).
    public mutating func replaceTransaction(_ newTransaction: Transaction) {
        guard newTransaction.id == id else { return }
        var replacement = newTransaction
        replacement.isDraft = true
        transaction = replacement
    }
}
