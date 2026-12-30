import CoreDomain
import ExportApi
import Foundation

/// Fetches transactions, runs them through `CSVSerializer`, and writes the result to a freshly-named
/// file in the temporary directory. A split is its parts (ADR 0067): one row each, sharing the
/// `groupId` column.
public struct ExportTransactionsUseCaseImpl: ExportTransactionsUseCase {
    // MARK: - Constructors

    public init(
        transactionRepository: TransactionRepository,
        accountRepository: AccountRepository,
        categoryRepository: CategoryRepository,
        serializer: CSVSerializer = CSVSerializer(),
        fileManager: FileManager = .default
    ) {
        self.transactionRepository = transactionRepository
        self.accountRepository = accountRepository
        self.categoryRepository = categoryRepository
        self.serializer = serializer
        self.fileManager = fileManager
    }

    // MARK: - Public Methods

    public func summaryAll() async throws -> ExportSummary {
        let transactions = try await transactionRepository.getTransactions(predicates: [])
        return makeSummary(transactions, fileName: Self.allFileName(for: Date()))
    }

    public func summary(from startDate: Date, to endDate: Date) async throws -> ExportSummary {
        let (from, to) = Self.dayBounds(from: startDate, to: endDate, calendar: .current)
        let transactions = try await transactionRepository.getTransactions(predicates: [
            .dateInRange(from: from, to: to)
        ])
        return makeSummary(transactions, fileName: Self.fileName(from: from, to: to))
    }

    public func executeAll() async throws -> URL {
        async let transactions = transactionRepository.getTransactions(predicates: [])
        async let accounts = accountRepository.getAccounts()
        async let categories = categoryRepository.getCategories()

        let csv = serializer.serialize(
            transactions: try await transactions,
            accounts: try await accounts,
            categories: try await categories
        )

        let fileURL = try writeCSV(csv, fileName: Self.allFileName(for: Date()))
        return fileURL
    }

    public func execute(from startDate: Date, to endDate: Date) async throws -> URL {
        let (from, to) = Self.dayBounds(from: startDate, to: endDate, calendar: .current)

        async let transactions = transactionRepository.getTransactions(predicates: [
            .dateInRange(from: from, to: to)
        ])
        async let accounts = accountRepository.getAccounts()
        async let categories = categoryRepository.getCategories()

        let csv = serializer.serialize(
            transactions: try await transactions,
            accounts: try await accounts,
            categories: try await categories
        )

        let fileURL = try writeCSV(csv, from: from, to: to)
        return fileURL
    }

    // MARK: - Private Variables

    private let transactionRepository: TransactionRepository
    private let accountRepository: AccountRepository
    private let categoryRepository: CategoryRepository
    private let serializer: CSVSerializer
    private let fileManager: FileManager
}

// MARK: - Private Methods
private extension ExportTransactionsUseCaseImpl {
    /// The whole days covered, in order. Arguments given backwards are swapped.
    static func dayBounds(from startDate: Date, to endDate: Date, calendar: Calendar) -> (Date, Date) {
        let startOfStartDay = calendar.startOfDay(for: startDate)
        let endOfEndDay = endOfDay(for: endDate, calendar: calendar)
        if startOfStartDay <= endOfEndDay {
            return (startOfStartDay, endOfEndDay)
        }
        return (calendar.startOfDay(for: endDate), endOfDay(for: startDate, calendar: calendar))
    }

    func makeSummary(_ transactions: [Transaction], fileName: String) -> ExportSummary {
        let dates = transactions.map(\.date)
        return ExportSummary(
            transactionCount: transactions.count,
            firstDate: dates.min(),
            lastDate: dates.max(),
            fileName: fileName
        )
    }

    func writeCSV(_ contents: String, fileName: String) throws -> URL {
        let url = fileManager.temporaryDirectory.appendingPathComponent(fileName)
        try contents.data(using: .utf8)?.write(to: url, options: .atomic)
        return url
    }

    func writeCSV(_ contents: String, from: Date, to: Date) throws -> URL {
        let fileName = Self.fileName(from: from, to: to)
        return try writeCSV(contents, fileName: fileName)
    }

    static func fileName(from: Date, to: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        let start = formatter.string(from: from)
        let end = formatter.string(from: to)
        return "keep_\(start)_\(end).csv"
    }

    static func allFileName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return "keep_all_\(formatter.string(from: date)).csv"
    }

    static func endOfDay(for date: Date, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: date)
        // 23:59:59 local time, inclusive.
        return calendar.date(byAdding: DateComponents(day: 1, second: -1), to: start) ?? date
    }
}
