import CoreDomain
import Foundation

/// A single parsed CSV row with raw string values mapped by column name.
///
/// The parser does not resolve names to domain ids — that is the Import use case's job,
/// which has access to account and category repositories.
public struct TransactionImportRow: Equatable {
    // MARK: - Public Variables

    /// 1-based source row number (header is row 1). Useful for surfacing error messages.
    public let lineNumber: Int
    public let date: Date
    /// Amount leaving the source account (positive). Zero when unused (income).
    public let fromAmount: Amount
    /// Amount arriving to the destination account (positive). Zero when unused (expense).
    public let toAmount: Amount
    /// Currency for `fromAmount` (may be empty if missing in the file).
    public let fromCurrency: String
    /// Currency for `toAmount` (may be empty when unused / not present).
    public let toCurrency: String
    public let type: TransactionType
    /// Primary account name from the file. For income/expense this is the only account column.
    ///
    /// For transfers this is the source account.
    public let fromAccount: String
    /// Transfer-only destination account name from the file (optional / may be empty for drafts).
    public let toAccount: String?
    public let category: String?
    public let note: String?
    public let description: String?
    public let groupId: String?
    public let tags: [String]

    // MARK: - Constructors

    public init(
        lineNumber: Int,
        date: Date,
        fromAmount: Amount,
        toAmount: Amount,
        fromCurrency: String,
        toCurrency: String,
        type: TransactionType,
        fromAccount: String,
        toAccount: String?,
        category: String?,
        note: String?,
        description: String?,
        groupId: String?,
        tags: [String] = []
    ) {
        self.lineNumber = lineNumber
        self.date = date
        self.fromAmount = fromAmount
        self.toAmount = toAmount
        self.fromCurrency = fromCurrency
        self.toCurrency = toCurrency
        self.type = type
        self.fromAccount = fromAccount
        self.toAccount = toAccount
        self.category = category
        self.note = note
        self.description = description
        self.groupId = groupId
        self.tags = tags
    }
}

/// Why a single CSV row can't be used. Structured so the feature layer can localize it.
public enum CSVRowIssue: Equatable, Sendable {
    case missingDate
    case invalidDate
    case invalidType
    case invalidAmount
    case missingAccount
    /// A transfer has only one of `to_amount` and `to_currency`.
    case incompleteTransferAmount
    case unreadable
}

/// Errors produced while parsing a CSV file or single row. Row-level errors do not abort
/// the whole import — they are collected into `CSVParser.Result.errors` alongside the
/// successfully parsed rows.
public enum CSVParserError: Error, Equatable {
    case emptyFile
    case missingRequiredColumns([String])
    case malformedRow(lineNumber: Int, reason: CSVRowIssue)
}
