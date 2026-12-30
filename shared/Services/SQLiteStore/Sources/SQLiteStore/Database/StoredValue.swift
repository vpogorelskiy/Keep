import CoreUtilities
import Foundation

/// How Swift values map to column values (see `LocalStoreMigrator` for the formats).
enum StoredValue {
    // MARK: - Public Methods

    /// Milliseconds since 1970, truncated like the document's timestamps, so a date read from the
    /// store equals the same date read from the document.
    static func milliseconds(_ date: Date) -> Int64 {
        Int64(date.timeIntervalSince1970 * Constants.millisecondsPerSecond)
    }

    static func date(milliseconds: Int64) -> Date {
        Date(timeIntervalSince1970: Double(milliseconds) / Constants.millisecondsPerSecond)
    }

    /// A string list as a JSON array. Strings always serialize, so the logged fallback can't happen
    /// in practice.
    static func json(_ list: [String]) -> String {
        guard !list.isEmpty else { return Constants.emptyList }
        do {
            let data = try JSONSerialization.data(withJSONObject: list)
            if let text = String(bytes: data, encoding: .utf8) {
                return text
            }
            Logger.shared.error("[StoredValue] encoded string list isn't UTF-8")
        } catch {
            Logger.shared.error("[StoredValue] could not encode a string list: \(error)")
        }
        return Constants.emptyList
    }

    /// A string list from a JSON array. A value that isn't one is logged and reads as empty: the store
    /// writes these columns itself. A rebuild from the document restores them only in synced tables;
    /// local-only rows (private recurring rules, drafts, favorites) keep the empty list.
    static func list(json text: String) -> [String] {
        guard text != Constants.emptyList else { return [] }
        do {
            if let list = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String] {
                return list
            }
            Logger.shared.error("[StoredValue] stored list isn't an array of strings: \(text.prefix(Constants.loggedPrefix))")
        } catch {
            Logger.shared.error("[StoredValue] could not decode a stored list: \(error)")
        }
        return []
    }

    // MARK: - Constants

    private enum Constants {
        static let millisecondsPerSecond = 1_000.0
        static let emptyList = "[]"
        static let loggedPrefix = 80
    }
}
