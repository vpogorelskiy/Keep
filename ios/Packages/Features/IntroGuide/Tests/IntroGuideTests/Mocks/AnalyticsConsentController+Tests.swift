import Analytics
import CoreUtilities
import Foundation

/// UserDefaults storage in memory, for one test.
final class InMemoryUserDefaultsStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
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

extension AnalyticsConsentController {
    /// A controller on in-memory storage with an analytics service that does nothing.
    @MainActor
    static func forTests(storage: UserDefaultsStorageProtocol) -> AnalyticsConsentController {
        AnalyticsConsentController(deps: ConsentTestDeps(storage: storage))
    }
}

// MARK: - ConsentTestDeps

private struct ConsentTestDeps: AnalyticsConsentControllerDeps {
    let storage: UserDefaultsStorageProtocol
    var analyticsService: any AnalyticsService { NoOpAnalyticsService() }
}
