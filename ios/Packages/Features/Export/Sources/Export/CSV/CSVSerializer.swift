import CoreDomain
import Foundation

/// Serializes transactions to a CSV string following `CSVSchema`.
///
/// A split is its parts (ADR 0067): each part is a row with the split's `groupId` in the `groupId`
/// column, so the split can be reconstructed on re-import; standalone transactions get an empty
/// `groupId`.
public struct CSVSerializer {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func serialize(
        transactions: [Transaction],
        accounts: [Account],
        categories: [SpendingCategory]
    ) -> String {
        let accountsById = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        let categoriesById = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })

        var lines: [String] = [CSVSchema.headerRow]

        for transaction in transactions {
            lines.append(
                row(
                    for: transaction,
                    accountsById: accountsById,
                    categoriesById: categoriesById
                )
            )
        }

        return lines.joined(separator: "\n")
    }

    /// Writes rows as they came from a file, keeping that file's separator.
    public func serialize(records: [[String]], delimiter: Character) -> String {
        records
            .map { $0.map { Self.escape($0, delimiter: delimiter) }.joined(separator: String(delimiter)) }
            .joined(separator: "\n")
    }

    // MARK: - Private Variables

    private static let amountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 8
        return formatter
    }()
}

// MARK: - Private Methods
private extension CSVSerializer {
    // swiftlint:disable:next function_body_length - moved unchanged from Storage; splitting it is a separate refactor
    func row(
        for transaction: Transaction,
        accountsById: [String: Account],
        categoriesById: [String: SpendingCategory]
    ) -> String {
        let fromAccount = accountsById[transaction.fromAccountId]
        let toAccount = accountsById[transaction.toAccountId]
        let category = transaction.categoryId.flatMap { categoriesById[$0] }

        // Income uses the to-leg for its primary values; expense/transfer use the from-leg.
        // The parser mirrors this convention when reading back.
        let fromAmountStr: String
        let fromCurrencyStr: String
        let fromAccountStr: String
        let toAmountStr: String
        let toCurrencyStr: String
        let toAccountStr: String

        switch transaction.type {
        case .expense:
            fromAmountStr = Self.formatAmount(transaction.fromAmount)
            fromCurrencyStr = fromAccount?.currencyCode ?? ""
            fromAccountStr = fromAccount?.name ?? ""
            toAmountStr = ""
            toCurrencyStr = ""
            toAccountStr = ""
        case .income:
            fromAmountStr = ""
            fromCurrencyStr = ""
            fromAccountStr = ""
            toAmountStr = Self.formatAmount(transaction.toAmount)
            toCurrencyStr = toAccount?.currencyCode ?? ""
            toAccountStr = toAccount?.name ?? ""
        case .transfer:
            let crossCurrency = toAccount != nil && toAccount?.currencyCode != fromAccount?.currencyCode
            fromAmountStr = Self.formatAmount(transaction.fromAmount)
            fromCurrencyStr = fromAccount?.currencyCode ?? ""
            fromAccountStr = fromAccount?.name ?? ""
            toAmountStr = crossCurrency ? Self.formatAmount(transaction.toAmount) : ""
            toCurrencyStr = crossCurrency ? (toAccount?.currencyCode ?? "") : ""
            toAccountStr = toAccount?.name ?? ""
        }

        let fields: [String] = [
            CSVSchema.dateFormatter.string(from: transaction.date),
            transaction.type.rawValue,
            fromAmountStr,
            fromCurrencyStr,
            fromAccountStr,
            toAmountStr,
            toCurrencyStr,
            toAccountStr,
            category.map { Self.categoryPath(for: $0, categoriesById: categoriesById) } ?? "",
            transaction.notes ?? "",
            transaction.description ?? "",
            transaction.groupId ?? "",
            transaction.tags.joined(separator: "|")
        ]

        return fields.map { Self.escape($0, delimiter: ",") }.joined(separator: ",")
    }

    static func formatAmount(_ value: Amount) -> String {
        amountFormatter.string(from: value.decimal as NSDecimalNumber) ?? value.description
    }

    static func categoryPath(for category: SpendingCategory, categoriesById: [String: SpendingCategory]) -> String {
        var names = [category.name]
        var current = category
        var visited = Set<String>()
        while let parentId = current.parentCategoryId,
              !visited.contains(parentId),
              let parent = categoriesById[parentId] {
            visited.insert(parentId)
            names.insert(parent.name, at: 0)
            current = parent
        }
        return names.joined(separator: "|")
    }

    /// RFC-4180 field escaping: wrap in double quotes when the field contains the delimiter, `"`,
    /// or a line break; double any embedded `"`.
    static func escape(_ field: String, delimiter: Character) -> String {
        let needsQuoting = field.contains(delimiter) || field.contains("\"") || field.contains("\n") || field.contains("\r")
        guard needsQuoting else { return field }
        let escaped = field.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }
}
