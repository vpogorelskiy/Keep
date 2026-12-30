import CoreUtilities
import Foundation

final class MockUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    private var storage: [String: Any] = [:]

    func value<T>(forKey key: String) -> T? {
        storage[key] as? T
    }

    func set<T>(_ value: T?, forKey key: String) {
        if let value = value {
            storage[key] = value
        } else {
            storage.removeValue(forKey: key)
        }
    }

    func remove(forKey key: String) {
        storage.removeValue(forKey: key)
    }

    func reset() {
        storage.removeAll()
    }
}
