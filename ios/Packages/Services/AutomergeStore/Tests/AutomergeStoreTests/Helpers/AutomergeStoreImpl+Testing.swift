import Analytics
@testable import AutomergeStore
import AutomergeStoreApi

extension AutomergeStoreImpl {
    /// A store whose reflected heads and DevTools switches are kept in memory instead of `UserDefaults`.
    ///
    /// Tests share no defaults this way. On Android, `UserDefaults` goes through SharedPreferences, which needs the
    /// JVM that `skip android test` doesn't start.
    static func makeForTesting(
        analytics: any AnalyticsService = NoOpAnalyticsService(),
        fileProvider: SpaceFileProvider
    ) -> AutomergeStoreImpl {
        let defaults = MockUserDefaultsStorage()
        return AutomergeStoreImpl(
            analytics: analytics,
            fileProvider: fileProvider,
            userDefaultsStorage: defaults,
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: defaults)
        )
    }
}
