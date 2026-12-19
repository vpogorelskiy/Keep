import CoreDomain
import Foundation

/// Outcome of a finished import, shown on the Result screen.
public struct ImportResult: Equatable, Sendable {
    public let imported: Int
    public let skippedDuplicates: Int
    /// Rows left out because they needed an account or category the user chose not to create.
    public let skippedMissingItems: Int
    public let issues: [ImportRowIssue]
    /// A split failed to save and couldn't be fully removed, so some of its rows may exist.
    public let hasLeftovers: Bool

    public init(
        imported: Int,
        skippedDuplicates: Int,
        skippedMissingItems: Int,
        issues: [ImportRowIssue],
        hasLeftovers: Bool = false
    ) {
        self.imported = imported
        self.skippedDuplicates = skippedDuplicates
        self.skippedMissingItems = skippedMissingItems
        self.issues = issues
        self.hasLeftovers = hasLeftovers
    }
}

/// Events emitted while an import writes. The stream ends after `.completed` or `.cancelled`,
/// or finishes throwing if the import fails. If some of what it wrote couldn't be removed, the
/// error is `.rollbackIncomplete`; otherwise nothing it wrote remains.
public enum ImportProgressEvent: Sendable, Equatable {
    case progress(current: Int, total: Int)
    case completed(ImportResult)
    /// The import was cancelled and everything it had written was removed.
    case cancelled
}

/// Why one row of the file can't be imported.
public enum ImportRowIssueReason: Equatable, Sendable {
    case missingDate
    case invalidDate
    case invalidType
    case invalidAmount
    case missingAccount
    case incompleteTransferAmount
    case unreadable
    /// The row is valid, but another row of the same split isn't, and a split is all-or-nothing.
    case otherRowInSplitFailed
    /// The rows of a split don't share one type and account.
    case inconsistentSplit
    /// The row was valid but couldn't be saved.
    case saveFailed
}

/// A row of an import file that was skipped, with the reason.
public struct ImportRowIssue: Equatable, Sendable, Identifiable {
    public let lineNumber: Int
    public let reason: ImportRowIssueReason

    public var id: Int { lineNumber }

    public init(
        lineNumber: Int,
        reason: ImportRowIssueReason
    ) {
        self.lineNumber = lineNumber
        self.reason = reason
    }
}

/// One side of a duplicate pair, ready to compare.
public struct ImportComparedTransaction: Equatable, Sendable {
    public let title: String?
    public let amount: Amount
    public let currencyCode: String
    public let type: TransactionType
    public let date: Date
    public let accountName: String
    public let categoryName: String?

    public init(
        title: String?,
        amount: Amount,
        currencyCode: String,
        type: TransactionType,
        date: Date,
        accountName: String,
        categoryName: String?
    ) {
        self.title = title
        self.amount = amount
        self.currencyCode = currencyCode
        self.type = type
        self.date = date
        self.accountName = accountName
        self.categoryName = categoryName
    }
}

/// A file row and the existing transaction it looks like.
public struct ImportDuplicatePair: Equatable, Sendable, Identifiable {
    public let lineNumber: Int
    /// The unit this row belongs to. Every row of a split shares one unit and one decision.
    public let unitId: String
    public let fileTransaction: ImportComparedTransaction
    public let existingTransaction: ImportComparedTransaction

    public var id: Int { lineNumber }

    public init(
        lineNumber: Int,
        unitId: String,
        fileTransaction: ImportComparedTransaction,
        existingTransaction: ImportComparedTransaction
    ) {
        self.lineNumber = lineNumber
        self.unitId = unitId
        self.fileTransaction = fileTransaction
        self.existingTransaction = existingTransaction
    }
}

/// What can be imported as one piece: a single row, or all the rows of a split.
public struct ImportUnitSummary: Equatable, Sendable {
    public let id: String
    public let rowCount: Int
    public let needsNewAccount: Bool
    public let needsNewCategory: Bool
    public let isDuplicate: Bool

    public init(
        id: String,
        rowCount: Int,
        needsNewAccount: Bool,
        needsNewCategory: Bool,
        isDuplicate: Bool
    ) {
        self.id = id
        self.rowCount = rowCount
        self.needsNewAccount = needsNewAccount
        self.needsNewCategory = needsNewCategory
        self.isDuplicate = isDuplicate
    }
}

/// The user's choices on the Review screen.
public struct ImportOptions: Equatable, Sendable {
    public var createAccounts: Bool
    public var createCategories: Bool
    /// Duplicate units to import anyway. Every other duplicate is skipped.
    public var importedDuplicateUnitIds: Set<String>

    public init(
        createAccounts: Bool = true,
        createCategories: Bool = true,
        importedDuplicateUnitIds: Set<String> = []
    ) {
        self.createAccounts = createAccounts
        self.createCategories = createCategories
        self.importedDuplicateUnitIds = importedDuplicateUnitIds
    }
}

/// What a file would do. Building it writes nothing.
public struct ImportPreview: Equatable, Sendable {
    public let fileName: String
    /// The file's text, kept so the import doesn't depend on the picked file staying readable.
    public let contents: String
    public let rowCount: Int
    public let firstDate: Date?
    public let lastDate: Date?
    public let newAccounts: [String]
    public let newCategories: [String]
    public let units: [ImportUnitSummary]
    public let duplicates: [ImportDuplicatePair]
    public let issues: [ImportRowIssue]

    public init(
        fileName: String,
        contents: String,
        rowCount: Int,
        firstDate: Date?,
        lastDate: Date?,
        newAccounts: [String],
        newCategories: [String],
        units: [ImportUnitSummary],
        duplicates: [ImportDuplicatePair],
        issues: [ImportRowIssue]
    ) {
        self.fileName = fileName
        self.contents = contents
        self.rowCount = rowCount
        self.firstDate = firstDate
        self.lastDate = lastDate
        self.newAccounts = newAccounts
        self.newCategories = newCategories
        self.units = units
        self.duplicates = duplicates
        self.issues = issues
    }
}

public extension ImportPreview {
    var rowsUsingNewAccounts: Int {
        units.filter(\.needsNewAccount).reduce(0) { $0 + $1.rowCount }
    }

    var rowsUsingNewCategories: Int {
        units.filter(\.needsNewCategory).reduce(0) { $0 + $1.rowCount }
    }

    var duplicateUnitIds: Set<String> {
        Set(units.filter(\.isDuplicate).map(\.id))
    }

    func isSkippedForMissingItems(_ unit: ImportUnitSummary, options: ImportOptions) -> Bool {
        (unit.needsNewAccount && !options.createAccounts) || (unit.needsNewCategory && !options.createCategories)
    }

    /// Rows that will be written with these choices.
    func importableRowCount(options: ImportOptions) -> Int {
        units.reduce(0) { sum, unit in
            if isSkippedForMissingItems(unit, options: options) { return sum }
            if unit.isDuplicate && !options.importedDuplicateUnitIds.contains(unit.id) { return sum }
            return sum + unit.rowCount
        }
    }
}

/// Lets the user stop a running import. The use case checks it between writes.
public final class ImportCancellationToken: @unchecked Sendable {
    // MARK: - Public Variables

    public var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// Asks the running import to stop at its next check between writes.
    public func cancel() {
        lock.lock()
        defer { lock.unlock() }
        cancelled = true
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var cancelled = false
}

/// Imports transactions from a CSV file in two steps: `preview` reads the file and writes
/// nothing, then `execute` writes what the user confirmed.
///
/// A split (rows sharing a non-empty `groupId`) is all-or-nothing: it imports whole or not at all.
public protocol ImportTransactionsUseCase {
    func preview(fileURL: URL) async throws -> ImportPreview

    func execute(
        preview: ImportPreview,
        options: ImportOptions,
        cancellation: ImportCancellationToken
    ) -> AsyncThrowingStream<ImportProgressEvent, Error>

    /// Writes a CSV with only the rows in `issues`, plus `row` and `issue` columns.
    ///
    /// - Returns: A file in the temporary directory; the caller removes it after use.
    func writeIssuesFile(preview: ImportPreview, issues: [ImportRowIssue]) async throws -> URL
}

/// Why an import stopped.
public enum ImportTransactionsError: Error, Equatable {
    case fileUnreadable
    /// The file has no transactions in it.
    case emptyFile
    case missingColumns([String])
    /// The import stopped, and some of what it had written couldn't be removed.
    case rollbackIncomplete
}
