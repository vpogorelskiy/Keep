import CoreUtilities
import Foundation

final class InMemoryUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    // MARK: - Public Methods

    func value<T>(forKey key: String) -> T? {
        values[key] as? T
    }

    func set<T>(_ value: T?, forKey key: String) {
        values[key] = value
    }

    func remove(forKey key: String) {
        values[key] = nil
    }

    // MARK: - Private Variables

    private var values: [String: Any] = [:]
}
