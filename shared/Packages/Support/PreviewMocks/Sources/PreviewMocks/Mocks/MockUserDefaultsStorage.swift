#if DEBUG
import CoreUtilities
import Foundation

public final class MockUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    private var storage: [String: Any] = [:]

    public init(defaultCurrencyId: String = "USD") {
        storage[UserDefaultsKey.defaultCurrencyId.rawValue] = defaultCurrencyId
    }

    public func value<T>(forKey key: String) -> T? {
        storage[key] as? T
    }

    public func set<T>(_ value: T?, forKey key: String) {
        if let value {
            storage[key] = value
        } else {
            storage.removeValue(forKey: key)
        }
    }

    public func remove(forKey key: String) {
        storage.removeValue(forKey: key)
    }
}
#endif
