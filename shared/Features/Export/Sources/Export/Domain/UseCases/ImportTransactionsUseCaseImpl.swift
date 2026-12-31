import Assets
import CoreDomain
import CoreUtilities
import ExportApi
import Foundation
import TransactionsApi

public protocol ImportTransactionsUseCaseImplDeps {
    var transactionRepository: TransactionRepository { get }
    var accountRepository: AccountRepository { get }
    var categoryRepository: CategoryRepository { get }
    var saveGroupTransactionUseCase: any SaveGroupTransactionUseCase { get }
    /// Used for new accounts when the file's row has no currency.
    var defaultCurrencyCode: String { get }
}

/// Reads a CSV file into a preview without writing, then writes what the user confirmed:
/// categories, accounts, standalone transactions in one batch, then each split.
public struct ImportTransactionsUseCaseImpl: ImportTransactionsUseCase {
    public typealias Deps = ImportTransactionsUseCaseImplDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        parser: CSVParser = CSVParser(),
        serializer: CSVSerializer = CSVSerializer(),
        fileManager: FileManager = .default
    ) {
        self.deps = deps
        self.parser = parser
        self.serializer = serializer
        self.fileManager = fileManager
    }

    // MARK: - Public Methods

    public func preview(fileURL: URL) async throws -> ImportPreview {
        let contents = try readContents(at: fileURL)
        let analysis = try await analyze(contents)
        guard !analysis.parseResult.records.isEmpty else {
            throw ImportTransactionsError.emptyFile
        }
        return ImportPreview(
            fileName: fileURL.lastPathComponent,
            contents: contents,
            rowCount: analysis.parseResult.records.count,
            firstDate: analysis.firstDate,
            lastDate: analysis.lastDate,
            newAccounts: analysis.newAccounts,
            newCategories: analysis.newCategories,
            units: analysis.summaries,
            duplicates: analysis.duplicates,
            issues: analysis.issues
        )
    }

    public func execute(
        preview: ImportPreview,
        options: ImportOptions,
        cancellation: ImportCancellationToken
    ) -> AsyncThrowingStream<ImportProgressEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    try await run(preview: preview, options: options, cancellation: cancellation, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    public func writeIssuesFile(preview: ImportPreview, issues: [ImportRowIssue]) async throws -> URL {
        let parsed = try parse(preview.contents)
        let extraColumns = Set([Constants.rowColumn, Constants.issueColumn])
        let keptIndexes = parsed.header.indices.filter {
            !extraColumns.contains(parsed.header[$0].trimmingCharacters(in: .whitespaces))
        }
        var records = [keptIndexes.map { parsed.header[$0] } + [Constants.rowColumn, Constants.issueColumn]]
        for issue in issues.sorted(by: { $0.lineNumber < $1.lineNumber }) {
            guard let record = parsed.records[issue.lineNumber] else { continue }
            let kept = keptIndexes.map { $0 < record.count ? record[$0] : "" }
            records.append(kept + [String(issue.lineNumber), Strings.Export.issueReason(issue.reason)])
        }
        let baseName = (preview.fileName as NSString).deletingPathExtension
        let url = fileManager.temporaryDirectory.appendingPathComponent("\(baseName)\(Constants.issuesFileSuffix)")
        guard let data = serializer.serialize(records: records, delimiter: parsed.delimiter).data(using: .utf8) else {
            throw ImportTransactionsError.fileUnreadable
        }
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let parser: CSVParser
    private let serializer: CSVSerializer
    private let fileManager: FileManager

    // MARK: - Constants

    private enum Constants {
        static let rowColumn = "row"
        static let issueColumn = "issue"
        static let issuesFileSuffix = "-issues.csv"
        static let progressPhases = 2
    }
}

// MARK: - Private Methods
private extension ImportTransactionsUseCaseImpl {
    struct PlannedSplit {
        let unit: ImportUnit
        let groupId: String
        let parts: [Transaction]
    }

    /// What has been written so far, so Cancel can remove it.
    final class Written {
        var categoryIds: [String] = []
        var accountIds: [String] = []
        var transactionIds: [String] = []
    }

    func readContents(at fileURL: URL) throws -> String {
        #if !os(Android)
        // Android's picked file is already a copy in the app's cache.
        let accessing = fileURL.startAccessingSecurityScopedResource()
        defer {
            if accessing { fileURL.stopAccessingSecurityScopedResource() }
        }
        #endif
        guard let data = try? Data(contentsOf: fileURL),
              let content = String(data: data, encoding: .utf8) else {
            throw ImportTransactionsError.fileUnreadable
        }
        return content
    }

    func parse(_ contents: String) throws -> CSVParser.Result {
        do {
            return try parser.parse(contents)
        } catch CSVParserError.emptyFile {
            throw ImportTransactionsError.emptyFile
        } catch CSVParserError.missingRequiredColumns(let columns) {
            throw ImportTransactionsError.missingColumns(columns)
        }
    }

    func analyze(_ contents: String) async throws -> ImportAnalysis {
        let parseResult = try parse(contents)
        let accounts = try await deps.accountRepository.getAccounts()
        let categories = try await deps.categoryRepository.getCategories()
        var existing: [Transaction] = []
        if let range = ImportAnalyzer.candidateRange(for: parseResult.rows) {
            existing = try await deps.transactionRepository.getTransactions(predicates: [
                .dateInRange(from: range.from, to: range.to)
            ])
        }
        let analyzer = ImportAnalyzer(
            accounts: accounts,
            categories: categories,
            existingTransactions: existing,
            defaultCurrencyCode: deps.defaultCurrencyCode
        )
        return analyzer.analyze(parseResult)
    }

    // swiftlint:disable:next function_body_length cyclomatic_complexity
    func run(
        preview: ImportPreview,
        options: ImportOptions,
        cancellation: ImportCancellationToken,
        continuation: AsyncThrowingStream<ImportProgressEvent, Error>.Continuation
    ) async throws {
        let analysis = try await analyze(preview.contents)

        var accountsByName = ImportAnalyzer.index(try await deps.accountRepository.getAccounts(), keyPath: \.name)
        let categories = try await deps.categoryRepository.getCategories()
        var categoriesByName = ImportAnalyzer.index(categories, keyPath: \.name)
        var categoriesByPath = ImportAnalyzer.buildCategoryPathIndex(categories)
        var newAccounts: [Account] = []
        var newCategories: [SpendingCategory] = []

        var standalone: [Transaction] = []
        var splits: [PlannedSplit] = []
        var skippedDuplicates = 0
        var skippedMissingItems = 0

        for (unit, summary) in zip(analysis.units, analysis.summaries) {
            if preview.isSkippedForMissingItems(summary, options: options) {
                skippedMissingItems += summary.rowCount
                continue
            }
            if summary.isDuplicate && !options.importedDuplicateUnitIds.contains(summary.id) {
                skippedDuplicates += summary.rowCount
                continue
            }
            let groupId = unit.isSplit ? UUID().uuidString : nil
            let transactions = unit.rows.map {
                buildTransaction(
                    from: $0,
                    groupId: groupId,
                    accountsByName: &accountsByName,
                    categoriesByName: &categoriesByName,
                    categoriesByPath: &categoriesByPath,
                    newAccounts: &newAccounts,
                    newCategories: &newCategories
                )
            }
            if let groupId {
                splits.append(PlannedSplit(unit: unit, groupId: groupId, parts: Self.sharingSplitFields(transactions)))
            } else {
                standalone += transactions
            }
        }

        let total = standalone.count + splits.reduce(0) { $0 + $1.parts.count }
        var imported = 0
        var issues = analysis.issues
        var hasLeftovers = false
        let written = Written()
        continuation.yield(.progress(current: 0, total: total))

        do {
            // Ids go in before each write: a repository can fail after part of a write has been saved.
            try throwIfCancelled(cancellation)
            written.categoryIds = newCategories.map(\.id)
            try await deps.categoryRepository.createCategories(newCategories)

            try throwIfCancelled(cancellation)
            written.accountIds = newAccounts.map(\.id)
            try await deps.accountRepository.createAccounts(newAccounts)

            try throwIfCancelled(cancellation)
            if !standalone.isEmpty {
                let count = standalone.count
                written.transactionIds += standalone.map(\.id)
                try await deps.transactionRepository.performBatch(standalone.map { .create($0) }) { staged, saved in
                    // Staging and saving each take half of the standalone rows' progress, so the bar never moves back.
                    let current = saved == 0 ? staged / Constants.progressPhases : (count + saved) / Constants.progressPhases
                    continuation.yield(.progress(current: current, total: total))
                }
                imported += count
                continuation.yield(.progress(current: imported, total: total))
            }

            for split in splits {
                try throwIfCancelled(cancellation)
                let splitIds = split.parts.map(\.id)
                written.transactionIds += splitIds
                do {
                    try await deps.saveGroupTransactionUseCase.execute(groupId: split.groupId, parts: split.parts, isEditing: false)
                    imported += split.parts.count
                    continuation.yield(.progress(current: imported, total: total))
                } catch {
                    Logger.shared.error("CSV import: saving a split failed: \(error.localizedDescription)")
                    issues += split.unit.rows.map { ImportRowIssue(lineNumber: $0.lineNumber, reason: .saveFailed) }
                    if await removeTransactions(ids: splitIds) {
                        written.transactionIds.removeAll { splitIds.contains($0) }
                    } else {
                        hasLeftovers = true
                    }
                }
            }
            try throwIfCancelled(cancellation)
        } catch is CancellationError {
            guard await rollBack(written) else { throw ImportTransactionsError.rollbackIncomplete }
            continuation.yield(.cancelled)
            return
        } catch {
            Logger.shared.error("CSV import failed, removing what was written: \(error.localizedDescription)")
            guard await rollBack(written) else { throw ImportTransactionsError.rollbackIncomplete }
            throw error
        }

        continuation.yield(.completed(ImportResult(
            imported: imported,
            skippedDuplicates: skippedDuplicates,
            skippedMissingItems: skippedMissingItems,
            issues: issues.sorted { $0.lineNumber < $1.lineNumber },
            hasLeftovers: hasLeftovers
        )))
    }

    func throwIfCancelled(_ cancellation: ImportCancellationToken) throws {
        if cancellation.isCancelled { throw CancellationError() }
    }

    /// Removes everything this run created: transactions, then accounts, then categories, so nothing
    /// points at a deleted record. If the transactions can't be removed, what they use stays too.
    ///
    /// - Returns: `false` if anything is left behind.
    func rollBack(_ written: Written) async -> Bool {
        if !written.transactionIds.isEmpty, await !removeTransactions(ids: written.transactionIds) {
            return false
        }
        var isComplete = true
        for id in written.accountIds {
            do {
                try await deps.accountRepository.deleteAccount(id: id)
            } catch {
                Logger.shared.error("CSV import rollback: removing an account failed: \(error.localizedDescription)")
                isComplete = false
            }
        }
        do {
            try await deps.categoryRepository.deleteCategories(ids: written.categoryIds)
        } catch {
            Logger.shared.error("CSV import rollback: removing \(written.categoryIds.count) categories failed: \(error.localizedDescription)")
            isComplete = false
        }
        return isComplete
    }

    /// - Returns: `false` if the transactions couldn't be removed.
    func removeTransactions(ids: [String]) async -> Bool {
        do {
            try await deps.transactionRepository.performBatch(ids.map { .delete(id: $0) })
            return true
        } catch {
            Logger.shared.error("CSV import rollback: removing \(ids.count) transactions failed: \(error.localizedDescription)")
            return false
        }
    }

    /// Resolves an existing account by name or builds a new one in memory.
    ///
    /// New accounts are appended to `newAccounts` and indexed in `accountsByName`.
    func resolveOrBuildAccount(
        name: String,
        currencyCode: String,
        accountsByName: inout [String: Account],
        newAccounts: inout [Account]
    ) -> Account {
        let name = name.normalizedEntityName
        if let existing = accountsByName[name] { return existing }

        let newAccount = Account(
            id: UUID().uuidString,
            name: name,
            type: .default,
            currencyCode: currencyCode.isEmpty ? deps.defaultCurrencyCode : currencyCode,
            initialBalance: 0
        )
        accountsByName[name] = newAccount
        newAccounts.append(newAccount)
        return newAccount
    }

    /// Resolves an existing category by path or builds the full path hierarchy in memory.
    ///
    /// New categories are appended to `newCategories` and indexed in the path/name dicts.
    func resolveOrBuildCategory(
        path: String?,
        transactionType: TransactionType,
        categoriesByName: inout [String: SpendingCategory],
        categoriesByPath: inout [String: SpendingCategory],
        newCategories: inout [SpendingCategory]
    ) -> String? {
        guard let path, !path.isEmpty else { return nil }

        let components = path.split(separator: "|").map { String($0).normalizedEntityName }
        guard !components.isEmpty else { return nil }

        let normalizedPath = components.joined(separator: "|")
        if let existing = categoriesByPath[normalizedPath] { return existing.id }
        if let existing = categoriesByName[normalizedPath] { return existing.id }

        let inferredType: CategoryType = transactionType == .income ? .income : .expense
        var parentId: String? = nil
        var lastCategory: SpendingCategory? = nil

        for (index, name) in components.enumerated() {
            let partialPath = components[0...index].joined(separator: "|")

            if let existing = categoriesByPath[partialPath] {
                parentId = existing.id
                lastCategory = existing
                continue
            }

            let newCategory = SpendingCategory(
                id: UUID().uuidString,
                name: name,
                parentCategoryId: parentId,
                icon: nil,
                type: inferredType
            )

            categoriesByPath[partialPath] = newCategory
            if categoriesByName[name] == nil { categoriesByName[name] = newCategory }
            newCategories.append(newCategory)

            parentId = newCategory.id
            lastCategory = newCategory
        }

        return lastCategory?.id
    }

    func buildTransaction(
        from row: TransactionImportRow,
        groupId: String?,
        accountsByName: inout [String: Account],
        categoriesByName: inout [String: SpendingCategory],
        categoriesByPath: inout [String: SpendingCategory],
        newAccounts: inout [Account],
        newCategories: inout [SpendingCategory]
    ) -> Transaction {
        let primaryCurrency = row.type == .income ? row.toCurrency : row.fromCurrency
        let primaryAccount = resolveOrBuildAccount(
            name: row.fromAccount,
            currencyCode: primaryCurrency,
            accountsByName: &accountsByName,
            newAccounts: &newAccounts
        )

        let toAccountId: String
        if row.type == .transfer, let toAccountName = row.toAccount, !toAccountName.isEmpty {
            let toAccount = resolveOrBuildAccount(
                name: toAccountName,
                currencyCode: row.toCurrency,
                accountsByName: &accountsByName,
                newAccounts: &newAccounts
            )
            toAccountId = toAccount.id
        } else {
            toAccountId = ""
        }

        let categoryId = resolveOrBuildCategory(
            path: row.category,
            transactionType: row.type,
            categoriesByName: &categoriesByName,
            categoriesByPath: &categoriesByPath,
            newCategories: &newCategories
        )

        return Transaction(
            type: row.type,
            fromAmount: row.fromAmount,
            toAmount: row.toAmount,
            fromAccountId: row.type == .income ? "" : primaryAccount.id,
            toAccountId: row.type == .expense ? "" : (row.type == .income ? primaryAccount.id : toAccountId),
            categoryId: categoryId,
            description: row.description,
            notes: row.note,
            date: row.date,
            tags: TagName.normalized(row.tags),
            groupId: groupId
        )
    }

    /// The rows of one split as its parts (ADR 0067): every part gets the split's shared fields, as a
    /// split saved in the app has. The date is the earliest row's, the description and note the
    /// longest, the tags every row's (rows exported by older versions may carry them on some rows only).
    /// `ImportAnalyzer` has already checked that the rows agree on type and account.
    static func sharingSplitFields(_ parts: [Transaction]) -> [Transaction] {
        let date = parts.map(\.date).min()
        let description = CoreDomain.Transaction.longestText(parts.map(\.description))
        let notes = CoreDomain.Transaction.longestText(parts.map(\.notes))
        let tags = TagName.normalized(parts.flatMap(\.tags))
        return parts.map { part in
            var part = part
            part.date = date ?? part.date
            part.description = description
            part.notes = notes
            part.tags = tags
            return part
        }
    }
}
