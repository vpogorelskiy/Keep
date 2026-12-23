import FactoryKit
import Foundation

extension Container {
    // MARK: - Storage

    /// UserDefaults storage for app preferences.
    ///
    /// Singleton to ensure consistent state across the app.
    public var userDefaultsStorage: Factory<UserDefaultsStorageProtocol> {
        self { UserDefaultsStorage() }
            .singleton
    }

    // MARK: - Formatting

    /// Formats user-visible dates according to the selected date format setting.
    ///
    /// Singleton so every screen observes the same format.
    public var appDateFormatter: Factory<AppDateFormatter> {
        self { AppDateFormatter(storage: self.userDefaultsStorage()) }
            .singleton
    }

    /// The calendar weeks are computed with (the First day of week setting).
    ///
    /// Singleton so every screen observes the same setting.
    public var appCalendar: Factory<AppCalendar> {
        self { AppCalendar(storage: self.userDefaultsStorage()) }
            .singleton
    }

    /// Background time after an intent answers (Siri entries, Apple Pay payments).
    public var backgroundTaskExtender: Factory<any BackgroundTaskExtending> {
        self { MainActor.assumeIsolated { UIApplicationBackgroundTasks() } }
    }
}
