import CoreUtilities
import Foundation

final class MockUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    // MARK: - Public Variables

    var values: [String: Any] = [:]

    // MARK: - Public Methods

    func value<T>(forKey key: String) -> T? {
        values[key] as? T
    }

    func set<T>(_ value: T?, forKey key: String) {
        if let value {
            values[key] = value
        } else {
            values.removeValue(forKey: key)
        }
    }

    func remove(forKey key: String) {
        values.removeValue(forKey: key)
    }
}
