import Assets
import CoreDomain
import Foundation
import VoiceInputApi

/// What a Siri entry needs to be interpreted. Stored on its draft
/// (`TransactionDraft.pendingInterpretation`) until the draft is filled in, so a Siri entry
/// survives the app being suspended mid-way (ADR 0036, 0037).
public struct SiriVoiceRequest: Codable, Equatable, Sendable {
    // MARK: - Public Variables

    public let text: String
    public let overrides: VoiceEntryOverrides
    /// The speech recognition language when it was spoken.
    public let localeIdentifier: String
    /// Interpretation attempts that failed.
    public var failedAttempts: Int

    // MARK: - Constructors

    public init(
        text: String,
        overrides: VoiceEntryOverrides,
        localeIdentifier: String,
        failedAttempts: Int = 0
    ) {
        self.text = text
        self.overrides = overrides
        self.localeIdentifier = localeIdentifier
        self.failedAttempts = failedAttempts
    }

    // MARK: - Public Methods

    public func encoded() throws -> Data {
        try JSONEncoder().encode(self)
    }

    public static func decoded(from data: Data) throws -> SiriVoiceRequest {
        try JSONDecoder().decode(SiriVoiceRequest.self, from: data)
    }

    /// The draft a Siri entry starts as: the spoken text as its note, no amount or account yet.
    public func bareDraft(
        id: String = UUID().uuidString,
        now: Date = Date()
    ) throws -> TransactionDraft {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let transaction = Transaction(
            id: id,
            type: overrides.transactionType ?? .expense,
            fromAmount: .zero,
            fromAccountId: "",
            notes: trimmed.isEmpty ? nil : Strings.VoiceInput.siriNote(trimmed),
            date: now,
            isDraft: true,
            createdAt: now,
            updatedAt: now
        )
        return TransactionDraft(
            transaction: transaction,
            spokenText: trimmed,
            pendingInterpretation: try encoded(),
            createdAt: now
        )
    }
}
