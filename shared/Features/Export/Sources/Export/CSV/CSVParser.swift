import CoreDomain
import Foundation

/// Parses a CSV string produced by `CSVSerializer` (or written by an external tool
/// following the same schema) into a collection of `TransactionImportRow` values.
///
/// Tolerates optional columns (`to_amount`, `to_currency`, `groupId`, `note`,
/// `description`, `category`, `to_account`, `tags`) and extra columns not in the
/// schema. Row-level issues are collected in `Result.errors` so a single malformed
/// row does not abort the whole import.
public struct CSVParser {
    // MARK: - Public Variables

    /// Columns the parser insists on: only those whose absence makes the whole file unsalvageable,
    /// whatever the row type. Missing any of them aborts the import. `from_amount` / `from_account`
    /// are intentionally excluded: income rows use the to-leg.
    public static let requiredColumns: Set<CSVSchema.Column> = [.date, .type]

    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func parse(_ content: String) throws -> Result {
        let content = Self.removingByteOrderMark(content)
        let delimiter = Self.detectDelimiter(in: content)
        let records = Self.parseRecords(content, delimiter: delimiter)
        guard let header = records.first else {
            throw CSVParserError.emptyFile
        }

        let columnIndex = Self.buildColumnIndex(header: header)
        let missing = Self.requiredColumns.subtracting(columnIndex.keys)
        guard missing.isEmpty else {
            throw CSVParserError.missingRequiredColumns(missing.map(\.rawValue).sorted())
        }

        var rows: [TransactionImportRow] = []
        var errors: [CSVParserError] = []
        var rawRecords: [Int: [String]] = [:]

        for (index, record) in records.enumerated() where index > 0 {
            let lineNumber = index + 1
            if record.allSatisfy(\.isEmpty) { continue }
            rawRecords[lineNumber] = record
            do {
                let row = try Self.makeRow(record: record, columnIndex: columnIndex, lineNumber: lineNumber)
                rows.append(row)
            } catch let error as CSVParserError {
                errors.append(error)
            } catch {
                errors.append(.malformedRow(lineNumber: lineNumber, reason: .unreadable))
            }
        }

        return Result(rows: rows, errors: errors, header: header, delimiter: delimiter, records: rawRecords)
    }

    // MARK: - Nested

    public struct Result: Equatable {
        public let rows: [TransactionImportRow]
        public let errors: [CSVParserError]
        /// The file's header, as written.
        public let header: [String]
        /// The separator found in the file: `,` or `;`.
        public let delimiter: Character
        /// Every non-empty data row by its row number, as written, so failed rows can be saved again.
        public let records: [Int: [String]]

        public init(
            rows: [TransactionImportRow],
            errors: [CSVParserError],
            header: [String] = [],
            delimiter: Character = Constants.comma,
            records: [Int: [String]] = [:]
        ) {
            self.rows = rows
            self.errors = errors
            self.header = header
            self.delimiter = delimiter
            self.records = records
        }

        /// The value of `column` in the row with this number, or `nil` when absent or empty.
        public func value(of column: CSVSchema.Column, line: Int) -> String? {
            guard let index = header.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == column.rawValue }),
                  let record = records[line], index < record.count, !record[index].isEmpty else {
                return nil
            }
            return record[index]
        }
    }

    public enum Constants {
        public static let comma: Character = ","
        static let semicolon: Character = ";"
        static let byteOrderMark = "\u{FEFF}"
    }
}

// MARK: - Private Methods
private extension CSVParser {
    static func removingByteOrderMark(_ content: String) -> String {
        content.hasPrefix(Constants.byteOrderMark) ? String(content.dropFirst()) : content
    }

    /// Semicolons win only when the header has more of them than commas.
    ///
    /// The Excel default in much of Europe writes `;`, and such files can hold commas inside decimal amounts.
    static func detectDelimiter(in content: String) -> Character {
        var inQuotes = false
        var commas = 0
        var semicolons = 0
        for character in content {
            if character == "\"" {
                inQuotes.toggle()
            } else if !inQuotes {
                if character.isNewline { break }
                if character == Constants.comma { commas += 1 }
                if character == Constants.semicolon { semicolons += 1 }
            }
        }
        return semicolons > commas ? Constants.semicolon : Constants.comma
    }

    static func buildColumnIndex(header: [String]) -> [CSVSchema.Column: Int] {
        var map: [CSVSchema.Column: Int] = [:]
        for (idx, name) in header.enumerated() {
            let key = name.trimmingCharacters(in: .whitespaces)
            if let column = CSVSchema.Column(rawValue: key), map[column] == nil {
                map[column] = idx
            }
        }
        return map
    }

    // swiftlint:disable:next function_body_length - moved unchanged from Storage; splitting it is a separate refactor
    static func makeRow(
        record: [String],
        columnIndex: [CSVSchema.Column: Int],
        lineNumber: Int
    ) throws -> TransactionImportRow {
        func field(_ column: CSVSchema.Column) -> String? {
            guard let idx = columnIndex[column], idx < record.count else { return nil }
            let value = record[idx]
            return value.isEmpty ? nil : value
        }

        guard let dateString = field(.date) else {
            throw CSVParserError.malformedRow(lineNumber: lineNumber, reason: .missingDate)
        }
        guard let date = CSVSchema.parseDate(dateString) else {
            throw CSVParserError.malformedRow(lineNumber: lineNumber, reason: .invalidDate)
        }

        // Parse type before amounts: the primary leg columns differ by type.
        guard let typeString = field(.type), let type = TransactionType(rawValue: typeString) else {
            throw CSVParserError.malformedRow(lineNumber: lineNumber, reason: .invalidType)
        }

        // Income stores its amount/currency/account in the to-leg; expense and transfer in the from-leg.
        let primaryAmountCol: CSVSchema.Column = type == .income ? .toAmount : .fromAmount
        let primaryCurrencyCol: CSVSchema.Column = type == .income ? .toCurrency : .fromCurrency
        let primaryAccountCol: CSVSchema.Column = type == .income ? .toAccount : .fromAccount

        guard let amountString = field(primaryAmountCol), let amount = CSVSchema.parseAmount(amountString) else {
            throw CSVParserError.malformedRow(lineNumber: lineNumber, reason: .invalidAmount)
        }

        guard let primaryAccount = field(primaryAccountCol) else {
            throw CSVParserError.malformedRow(lineNumber: lineNumber, reason: .missingAccount)
        }

        let currency = field(primaryCurrencyCol) ?? ""

        // Secondary leg is only used by cross-currency transfers.
        let parsedToAmount = type == .transfer ? field(.toAmount).flatMap(CSVSchema.parseAmount) : nil
        let parsedToCurrency = type == .transfer ? field(.toCurrency) : nil

        if type == .transfer, (parsedToAmount == nil) != (parsedToCurrency == nil) {
            throw CSVParserError.malformedRow(
                lineNumber: lineNumber,
                reason: .incompleteTransferAmount
            )
        }

        let fromAmount: Amount
        let toAmount: Amount
        let fromCurrency: String
        let toCurrency: String

        switch type {
        case .expense:
            fromAmount = amount
            toAmount = 0
            fromCurrency = currency
            toCurrency = ""
        case .income:
            fromAmount = 0
            toAmount = amount
            fromCurrency = ""
            toCurrency = currency
        case .transfer:
            fromAmount = amount
            toAmount = parsedToAmount ?? amount
            fromCurrency = currency
            toCurrency = parsedToCurrency ?? ""
        }

        let tags: [String] = field(.tags)
            .map { $0.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
            ?? []

        return TransactionImportRow(
            lineNumber: lineNumber,
            date: date,
            fromAmount: fromAmount,
            toAmount: toAmount,
            fromCurrency: fromCurrency,
            toCurrency: toCurrency,
            type: type,
            fromAccount: primaryAccount,
            toAccount: type == .transfer ? field(.toAccount) : nil,
            category: field(.category),
            note: field(.note),
            description: field(.description),
            groupId: field(.groupId),
            tags: tags
        )
    }

    // swiftlint:disable function_body_length
    /// RFC-4180 aware split: quoted fields may contain the delimiter, `"` (doubled), and line
    /// breaks. Returns one `[String]` per record. Accepts LF, CRLF, and CR line endings.
    static func parseRecords(_ content: String, delimiter: Character) -> [[String]] {
        var records: [[String]] = []
        var currentRecord: [String] = []
        var currentField = ""
        var inQuotes = false

        let characters = Array(content)
        var index = 0
        while index < characters.count {
            let character = characters[index]

            if inQuotes {
                if character == "\"" {
                    let next = index + 1 < characters.count ? characters[index + 1] : nil
                    if next == "\"" {
                        currentField.append("\"")
                        index += 2
                        continue
                    } else {
                        inQuotes = false
                        index += 1
                        continue
                    }
                }
                currentField.append(character)
                index += 1
                continue
            }

            switch character {
            case "\"":
                inQuotes = true
                index += 1
            case delimiter:
                currentRecord.append(currentField)
                currentField = ""
                index += 1
            case "\r\n", "\n", "\r":
                // Swift treats \r\n as a single Character (one grapheme cluster), so
                // all three line-ending styles land here with a single index advance.
                currentRecord.append(currentField)
                records.append(currentRecord)
                currentRecord = []
                currentField = ""
                index += 1
            default:
                currentField.append(character)
                index += 1
            }
        }

        if !currentField.isEmpty || !currentRecord.isEmpty {
            currentRecord.append(currentField)
            records.append(currentRecord)
        }

        return records
    }
    // swiftlint:enable function_body_length
}
