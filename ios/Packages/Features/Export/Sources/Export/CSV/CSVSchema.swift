import CoreDomain
import Foundation

/// Ordered column layout for the exported CSV.
///
/// `groupId` is optional — it is empty for standalone transactions and carries the split's
/// `groupId` for each part of a split (ADR 0067).
///
/// Date format is ISO-8601 (`yyyy-MM-dd`) using the POSIX locale so round-trips are
/// locale-agnostic.
public enum CSVSchema {
    public enum Column: String, CaseIterable {
        case date
        case type
        case fromAmount = "from_amount"
        case fromCurrency = "from_currency"
        case fromAccount = "from_account"
        case toAmount = "to_amount"
        case toCurrency = "to_currency"
        case toAccount = "to_account"
        case category
        case note
        case description
        case groupId
        case tags
    }

    public static let headerColumns: [String] = Column.allCases.map(\.rawValue)

    public static let headerRow: String = headerColumns.joined(separator: ",")

    public static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// Parses an amount string tolerating common locale formats:
    /// - space / NBSP as thousands separator (`10 000,00` → 10000.0)
    /// - comma as decimal separator (`1 437,86` → 1437.86)
    /// - period as decimal separator (`45.50` → 45.5, our canonical format)
    /// When both separators appear, whichever comes last is treated as decimal.
    /// Amounts beyond `Amount.maxInputMagnitude` are rejected.
    public static func parseAmount(_ string: String) -> Amount? {
        var normalized = string.filter { !$0.isWhitespace && $0 != "\u{00A0}" }
        guard !normalized.isEmpty else { return nil }

        let lastComma = normalized.lastIndex(of: ",")
        let lastPeriod = normalized.lastIndex(of: ".")

        switch (lastComma, lastPeriod) {
        case let (comma?, period?) where comma > period:
            normalized = normalized.replacingOccurrences(of: ".", with: "")
            normalized = normalized.replacingOccurrences(of: ",", with: ".")
        case let (comma?, period?) where period > comma:
            normalized = normalized.replacingOccurrences(of: ",", with: "")
        case (let comma?, nil):
            normalized.replaceSubrange(comma...comma, with: ".")
        default:
            break
        }
        return Amount(string: normalized)
    }

    /// Tries the canonical export format first, then common import variants.
    public static func parseDate(_ string: String) -> Date? {
        for formatter in allDateFormatters {
            if let date = formatter.date(from: string) { return date }
        }
        return nil
    }

    // MARK: - Private

    private static let allDateFormatters: [DateFormatter] = {
        let formats = ["yyyy-MM-dd", "dd.MM.yyyy", "MM/dd/yyyy", "dd/MM/yyyy", "yyyy/MM/dd"]
        return formats.map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = format
            return formatter
        }
    }()
}
