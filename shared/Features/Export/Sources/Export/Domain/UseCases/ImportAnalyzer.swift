import CoreDomain
import CoreUtilities
import ExportApi
import Foundation

/// Rows that import as one piece: a single row, or all the rows of a split.
struct ImportUnit {
    let id: String
    let rows: [TransactionImportRow]
    let isSplit: Bool
}

/// Everything the import knows about a file, built without writing.
struct ImportAnalysis {
    let parseResult: CSVParser.Result
    let units: [ImportUnit]
    let summaries: [ImportUnitSummary]
    let duplicates: [ImportDuplicatePair]
    let issues: [ImportRowIssue]
    let newAccounts: [String]
    let newCategories: [String]
    let firstDate: Date?
    let lastDate: Date?
}

/// Sorts a parsed file into units, problems, new items and likely duplicates.
struct ImportAnalyzer {
    // MARK: - Constructors

    init(
        accounts: [Account],
        categories: [SpendingCategory],
        existingTransactions: [Transaction],
        defaultCurrencyCode: String,
        localCalendar: Calendar = .current
    ) {
        self.accounts = accounts
        self.existingTransactions = existingTransactions
        self.defaultCurrencyCode = defaultCurrencyCode
        self.localCalendar = localCalendar
        accountsByName = Self.index(accounts, keyPath: \.name)
        accountsById = Self.index(accounts, keyPath: \.id)
        categoryNamesById = Self.index(categories, keyPath: \.id).mapValues(\.name)
        categoriesByName = Self.index(categories, keyPath: \.name)
        categoriesByPath = Self.buildCategoryPathIndex(categories)
    }

    // MARK: - Public Methods

    func analyze(_ parseResult: CSVParser.Result) -> ImportAnalysis {
        let (units, issues) = sortIntoUnits(parseResult)
        let duplicateMatches = findDuplicates(in: units)

        var newAccounts: [String] = []
        var newCategories: [String] = []
        var summaries: [ImportUnitSummary] = []
        for unit in units {
            let missingAccounts = unit.rows.flatMap(missingAccounts(of:))
            let missingCategories = unit.rows.compactMap(missingCategory(of:))
            for name in missingAccounts where !newAccounts.contains(name) { newAccounts.append(name) }
            for path in missingCategories where !newCategories.contains(path) { newCategories.append(path) }
            summaries.append(ImportUnitSummary(
                id: unit.id,
                rowCount: unit.rows.count,
                needsNewAccount: !missingAccounts.isEmpty,
                needsNewCategory: !missingCategories.isEmpty,
                isDuplicate: unit.rows.allSatisfy { duplicateMatches[$0.lineNumber] != nil }
            ))
        }

        let dates = parseResult.rows.map(\.date)
        return ImportAnalysis(
            parseResult: parseResult,
            units: units,
            summaries: summaries,
            duplicates: duplicatePairs(units: units, matches: duplicateMatches),
            issues: issues.sorted { $0.lineNumber < $1.lineNumber },
            newAccounts: newAccounts,
            newCategories: newCategories.map { $0.replacingOccurrences(of: Constants.pathSeparator, with: Constants.pathDisplaySeparator) },
            firstDate: dates.min().map(localDate(fromFileDate:)),
            lastDate: dates.max().map(localDate(fromFileDate:))
        )
    }

    /// The range of existing transactions that can match rows dated between these days. One extra
    /// day each side covers the gap between the file's UTC days and the device's local days.
    static func candidateRange(for rows: [TransactionImportRow]) -> (from: Date, to: Date)? {
        let dates = rows.map(\.date)
        guard let first = dates.min(), let last = dates.max() else { return nil }
        return (first.addingTimeInterval(-Constants.secondsPerDay), last.addingTimeInterval(Constants.secondsPerDay * 2))
    }

    static func buildCategoryPathIndex(_ categories: [SpendingCategory]) -> [String: SpendingCategory] {
        let byId = Self.index(categories, keyPath: \.id)
        var index: [String: SpendingCategory] = [:]
        for category in categories {
            var names = [category.name]
            var current = category
            while let parentId = current.parentCategoryId, let parent = byId[parentId] {
                names.insert(parent.name, at: 0)
                current = parent
            }
            let path = names.joined(separator: Constants.pathSeparator)
            if index[path] == nil { index[path] = category }
        }
        return index
    }

    static func index<Value, Key: Hashable>(
        _ values: [Value],
        keyPath: KeyPath<Value, Key>
    ) -> [Key: Value] {
        var map: [Key: Value] = [:]
        for value in values {
            let key = value[keyPath: keyPath]
            if map[key] == nil { map[key] = value }
        }
        return map
    }

    // MARK: - Private Variables

    private let accounts: [Account]
    private let existingTransactions: [Transaction]
    private let defaultCurrencyCode: String
    private let localCalendar: Calendar
    private let accountsByName: [String: Account]
    private let accountsById: [String: Account]
    private let categoryNamesById: [String: String]
    private let categoriesByName: [String: SpendingCategory]
    private let categoriesByPath: [String: SpendingCategory]

    // MARK: - Constants

    private enum Constants {
        static let pathSeparator = "|"
        static let pathDisplaySeparator = " › "
        static let secondsPerDay: TimeInterval = 86_400
        static let localDisplayHour = 12
        static let unitPrefixSplit = "split:"
        static let unitPrefixRow = "row:"
    }
}

// MARK: - Private Methods
private extension ImportAnalyzer {
    /// Calendar day, type, amount and accounts. Time of day never counts: the user can't enter one.
    struct MatchKey: Hashable {
        let dayNumber: Int
        let type: TransactionType
        let amount: Amount
        let primaryAccountId: String
        let transferAccountId: String
    }

    /// Failed rows, splits with a failed row and splits whose rows disagree on type or account
    /// become issues; everything else becomes a unit.
    func sortIntoUnits(_ parseResult: CSVParser.Result) -> (units: [ImportUnit], issues: [ImportRowIssue]) {
        var issues = parseResult.errors.compactMap(Self.issue(from:))
        let failedSplitIds = Set(issues.compactMap { parseResult.value(of: .groupId, line: $0.lineNumber) })

        var units: [ImportUnit] = []
        for unit in Self.makeUnits(parseResult.rows) {
            if unit.isSplit, let groupId = unit.rows[0].groupId, failedSplitIds.contains(groupId) {
                issues += unit.rows.map { ImportRowIssue(lineNumber: $0.lineNumber, reason: .otherRowInSplitFailed) }
            } else if unit.isSplit, !Self.isConsistent(unit.rows) {
                issues += unit.rows.map { ImportRowIssue(lineNumber: $0.lineNumber, reason: .inconsistentSplit) }
            } else {
                units.append(unit)
            }
        }
        return (units, issues)
    }

    func duplicatePairs(units: [ImportUnit], matches: [Int: Transaction]) -> [ImportDuplicatePair] {
        var pairs: [ImportDuplicatePair] = []
        for unit in units {
            for row in unit.rows {
                guard let existing = matches[row.lineNumber] else { continue }
                pairs.append(ImportDuplicatePair(
                    lineNumber: row.lineNumber,
                    unitId: unit.id,
                    fileTransaction: compared(row),
                    existingTransaction: compared(existing)
                ))
            }
        }
        return pairs
    }

    static func issue(from error: CSVParserError) -> ImportRowIssue? {
        guard case let .malformedRow(lineNumber, reason) = error else { return nil }
        let mapped: ImportRowIssueReason
        switch reason {
        case .missingDate: mapped = .missingDate
        case .invalidDate: mapped = .invalidDate
        case .invalidType: mapped = .invalidType
        case .invalidAmount: mapped = .invalidAmount
        case .missingAccount: mapped = .missingAccount
        case .incompleteTransferAmount: mapped = .incompleteTransferAmount
        case .unreadable: mapped = .unreadable
        }
        return ImportRowIssue(lineNumber: lineNumber, reason: mapped)
    }

    static func makeUnits(_ rows: [TransactionImportRow]) -> [ImportUnit] {
        var units: [ImportUnit] = []
        var splitIndexes: [String: Int] = [:]
        for row in rows {
            guard let groupId = row.groupId, !groupId.isEmpty else {
                units.append(ImportUnit(id: "\(Constants.unitPrefixRow)\(row.lineNumber)", rows: [row], isSplit: false))
                continue
            }
            if let index = splitIndexes[groupId] {
                let unit = units[index]
                units[index] = ImportUnit(id: unit.id, rows: unit.rows + [row], isSplit: true)
            } else {
                splitIndexes[groupId] = units.count
                units.append(ImportUnit(id: "\(Constants.unitPrefixSplit)\(groupId)", rows: [row], isSplit: true))
            }
        }
        return units
    }

    static func isConsistent(_ rows: [TransactionImportRow]) -> Bool {
        guard let first = rows.first else { return true }
        return rows.allSatisfy {
            $0.type == first.type && $0.fromAccount.normalizedEntityName == first.fromAccount.normalizedEntityName
        }
    }

    func missingAccounts(of row: TransactionImportRow) -> [String] {
        let names = [row.fromAccount, row.toAccount].compactMap { $0?.normalizedEntityName }.filter { !$0.isEmpty }
        return names.filter { accountsByName[$0] == nil }
    }

    /// The normalized category path this row needs created, if any.
    func missingCategory(of row: TransactionImportRow) -> String? {
        guard let category = row.category, !category.isEmpty else { return nil }
        let path = category
            .split(separator: Character(Constants.pathSeparator))
            .map { String($0).normalizedEntityName }
            .joined(separator: Constants.pathSeparator)
        guard !path.isEmpty, categoriesByPath[path] == nil, categoriesByName[path] == nil else { return nil }
        return path
    }

    /// Pairs rows with existing transactions. Each existing one matches at most once, and a split
    /// counts only if every row matches.
    func findDuplicates(in units: [ImportUnit]) -> [Int: Transaction] {
        var candidates: [MatchKey: [Transaction]] = [:]
        for transaction in existingTransactions {
            for key in matchKeys(of: transaction) {
                candidates[key, default: []].append(transaction)
            }
        }

        var usedIds = Set<String>()
        var matches: [Int: Transaction] = [:]
        for unit in units {
            var unitMatches: [Int: Transaction] = [:]
            var unitUsedIds = usedIds
            for row in unit.rows {
                guard let key = matchKey(of: row),
                      let best = bestCandidate(for: row, among: candidates[key] ?? [], excluding: unitUsedIds) else {
                    unitMatches = [:]
                    break
                }
                unitMatches[row.lineNumber] = best
                unitUsedIds.insert(best.id)
            }
            if unitMatches.count == unit.rows.count {
                matches.merge(unitMatches) { first, _ in first }
                usedIds = unitUsedIds
            }
        }
        return matches
    }

    func bestCandidate(
        for row: TransactionImportRow,
        among candidates: [Transaction],
        excluding usedIds: Set<String>
    ) -> Transaction? {
        var best: (transaction: Transaction, score: Int)?
        for candidate in candidates where !usedIds.contains(candidate.id) {
            let score = closeness(of: row, to: candidate)
            if best == nil || score > (best?.score ?? 0) {
                best = (candidate, score)
            }
        }
        return best?.transaction
    }

    func closeness(of row: TransactionImportRow, to transaction: Transaction) -> Int {
        var score = 0
        if row.note == transaction.notes { score += 1 }
        if row.description == transaction.description { score += 1 }
        if lastPathComponent(row.category) == transaction.categoryId.flatMap({ categoryNamesById[$0] }) { score += 1 }
        return score
    }

    /// A stored date can be read as two days.
    ///
    /// The UTC day a file exported from Keep carries, and the device's local day that a hand-made file would
    /// use. Either one is the same calendar date.
    func matchKeys(of transaction: Transaction) -> Set<MatchKey> {
        let primaryAccountId = transaction.type == .income ? transaction.toAccountId : transaction.fromAccountId
        let transferAccountId = transaction.type == .transfer ? transaction.toAccountId : ""
        let amount = transaction.type == .income ? transaction.toAmount : transaction.fromAmount
        let days = [Self.dayNumber(of: transaction.date, in: Self.utcCalendar), Self.dayNumber(of: transaction.date, in: localCalendar)]
        return Set(days.map {
            MatchKey(
                dayNumber: $0,
                type: transaction.type,
                amount: amount,
                primaryAccountId: primaryAccountId,
                transferAccountId: transferAccountId
            )
        })
    }

    func matchKey(of row: TransactionImportRow) -> MatchKey? {
        guard let primary = accountsByName[row.fromAccount.normalizedEntityName] else { return nil }
        var transferAccountId = ""
        if row.type == .transfer, let name = row.toAccount?.normalizedEntityName, !name.isEmpty {
            guard let account = accountsByName[name] else { return nil }
            transferAccountId = account.id
        }
        return MatchKey(
            dayNumber: Self.dayNumber(of: row.date, in: Self.utcCalendar),
            type: row.type,
            amount: row.type == .income ? row.toAmount : row.fromAmount,
            primaryAccountId: primary.id,
            transferAccountId: transferAccountId
        )
    }

    static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// Year, month and day as one number; nothing finer takes part in a match.
    static func dayNumber(of date: Date, in calendar: Calendar) -> Int {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return (components.year ?? 0) * 10_000 + (components.month ?? 0) * 100 + (components.day ?? 0)
    }

    func compared(_ row: TransactionImportRow) -> ImportComparedTransaction {
        let primaryAccount = accountsByName[row.fromAccount.normalizedEntityName]
        let fileCurrency = row.type == .income ? row.toCurrency : row.fromCurrency
        return ImportComparedTransaction(
            title: row.note ?? row.description,
            amount: row.type == .income ? row.toAmount : row.fromAmount,
            currencyCode: fileCurrency.isEmpty ? (primaryAccount?.currencyCode ?? defaultCurrencyCode) : fileCurrency,
            type: row.type,
            date: localDate(fromFileDate: row.date),
            accountName: row.fromAccount.normalizedEntityName,
            categoryName: lastPathComponent(row.category)
        )
    }

    func compared(_ transaction: Transaction) -> ImportComparedTransaction {
        let accountId = transaction.type == .income ? transaction.toAccountId : transaction.fromAccountId
        let account = accountsById[accountId]
        return ImportComparedTransaction(
            title: transaction.notes ?? transaction.description,
            amount: transaction.type == .income ? transaction.toAmount : transaction.fromAmount,
            currencyCode: account?.currencyCode ?? defaultCurrencyCode,
            type: transaction.type,
            date: transaction.date,
            accountName: account?.name ?? "",
            categoryName: transaction.categoryId.flatMap { categoryNamesById[$0] }
        )
    }

    func lastPathComponent(_ path: String?) -> String? {
        path?.split(separator: Character(Constants.pathSeparator)).last.map { String($0).normalizedEntityName }
    }

    /// A file date is midnight UTC of its day. For display, use midday of that same day on the
    /// device, so it reads as the date in the file whatever the time zone.
    func localDate(fromFileDate date: Date) -> Date {
        var components = Self.utcCalendar.dateComponents([.year, .month, .day], from: date)
        components.hour = Constants.localDisplayHour
        return localCalendar.date(from: components) ?? date
    }
}
