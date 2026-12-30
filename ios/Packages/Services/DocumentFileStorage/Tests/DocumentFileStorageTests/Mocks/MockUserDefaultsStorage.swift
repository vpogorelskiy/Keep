import CoreUtilities
import Foundation

final class MockUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    private var store: [String: Any] = [:]

    func value<T>(forKey key: String) -> T? {
        store[key] as? T
    }

    func set<T>(_ value: T?, forKey key: String) {
        if let value {
            store[key] = value
        } else {
            store.removeValue(forKey: key)
        }
    }

    func remove(forKey key: String) {
        store.removeValue(forKey: key)
    }
}

