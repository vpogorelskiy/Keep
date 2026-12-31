import Foundation

/// Arrays and dictionaries as JSON text, for a preferences store that keeps only single values.
///
/// Android's `SharedPreferences` is one: Skip's `UserDefaults` ignores a collection without an error.
enum CollectionPreferenceCoding {
    /// Returns the text to store for `value`, or `nil` when it isn't a collection and can be stored as it is.
    static func text<T>(for value: T) throws -> String? {
        guard value is [Any] || value is [String: Any], let encodable = value as? Encodable else { return nil }
        return String(bytes: try JSONEncoder().encode(encodable), encoding: .utf8)
    }

    /// Returns the collection `text` was made from, or `nil` when `T` isn't one.
    static func value<T>(from text: String) throws -> T? {
        guard T.self is ExpressibleByArrayLiteral.Type || T.self is ExpressibleByDictionaryLiteral.Type,
              let decodable = T.self as? Decodable.Type else { return nil }
        return try JSONDecoder().decode(decodable, from: Data(text.utf8)) as? T
    }
}
