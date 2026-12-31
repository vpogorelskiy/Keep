import Foundation

// MARK: - Protocol

/// Reads and writes `UserDefaults` values.
public protocol UserDefaultsStorageProtocol: Sendable {
    /// Retrieves a value for the specified key.
    /// - Parameter key: The key to look up.
    /// - Returns: The value if it exists and can be cast to the expected type, nil otherwise.
    func value<T>(forKey key: String) -> T?

    /// Stores a value for the specified key.
    /// - Parameters:
    ///   - value: The value to store, or nil to remove.
    ///   - key: The key to associate with the value.
    func set<T>(_ value: T?, forKey key: String)

    /// Removes the value for the specified key.
    /// - Parameter key: The key to remove.
    func remove(forKey key: String)
}

// MARK: - Implementation

/// Concrete implementation of UserDefaultsStorageProtocol using Foundation's UserDefaults.
public final class UserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    private let defaults: Foundation.UserDefaults

    /// Creates a new UserDefaultsStorage instance.
    /// - Parameter defaults: The UserDefaults instance to use; `nil` means `.standard`.
    // Spelled `Foundation.UserDefaults`: on Android Skip declares an internal `UserDefaults` alias backed by
    // SharedPreferences, so `.standard` must be resolved in the body, not in a default argument.
    public init(defaults: Foundation.UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults.standard
    }

    public func value<T>(forKey key: String) -> T? {
        let stored = defaults.object(forKey: key)
        #if os(Android)
        if let text = stored as? String, let collection: T = collection(from: text, forKey: key) {
            return collection
        }
        #endif
        return stored as? T
    }

    public func set<T>(_ value: T?, forKey key: String) {
        if let value = value {
            #if os(Android)
            if let text = collectionText(for: value, key: key) {
                defaults.set(text, forKey: key)
                return
            }
            #endif
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    public func remove(forKey key: String) {
        defaults.removeObject(forKey: key)
    }
}

// MARK: - Private Methods

#if os(Android)
private extension UserDefaultsStorage {
    func collection<T>(
        from text: String,
        forKey key: String
    ) -> T? {
        do {
            return try CollectionPreferenceCoding.value(from: text)
        } catch {
            Logger.shared.error("Reading the preference \(key) failed: \(error)")
            return nil
        }
    }

    func collectionText<T>(
        for value: T,
        key: String
    ) -> String? {
        do {
            return try CollectionPreferenceCoding.text(for: value)
        } catch {
            Logger.shared.error("Saving the preference \(key) failed: \(error)")
            return nil
        }
    }
}
#endif
