import Foundation

/// What an export would contain, shown before the user commits to it.
public struct ExportSummary: Equatable, Sendable {
    public let transactionCount: Int
    public let firstDate: Date?
    public let lastDate: Date?
    public let fileName: String

    public init(
        transactionCount: Int,
        firstDate: Date?,
        lastDate: Date?,
        fileName: String
    ) {
        self.transactionCount = transactionCount
        self.firstDate = firstDate
        self.lastDate = lastDate
        self.fileName = fileName
    }
}

/// Exports transactions to a temporary `.csv` file.
///
/// A split is its parts (ADR 0067): each part is a row, and its `groupId` goes into the `groupId`
/// column so the split can be reconstructed on re-import. Every part carries the split's tags.
public protocol ExportTransactionsUseCase {
    /// Describes the export of every transaction.
    func summaryAll() async throws -> ExportSummary

    /// Describes the export of the transactions in the given date range.
    func summary(from startDate: Date, to endDate: Date) async throws -> ExportSummary

    /// Exports all transactions without any date filtering.
    ///
    /// - Returns: URL of a freshly-written `.csv` file in the app's temporary directory.
    ///            The caller is responsible for cleaning the file up after use
    ///            (e.g. after the share sheet is dismissed).
    func executeAll() async throws -> URL

    /// Exports the transactions in the given date range.
    ///
    /// - Parameters:
    ///   - startDate: Range start (inclusive). If after `endDate`, the implementation swaps the arguments.
    ///   - endDate: Range end (inclusive).
    /// - Returns: URL of a freshly-written `.csv` file in the app's temporary directory.
    ///            The caller is responsible for cleaning the file up after use
    ///            (e.g. after the share sheet is dismissed).
    func execute(from startDate: Date, to endDate: Date) async throws -> URL
}
