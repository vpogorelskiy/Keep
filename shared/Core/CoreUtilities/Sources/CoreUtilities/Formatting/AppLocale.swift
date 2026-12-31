import Foundation

/// The locale and first day of the week that the app formats with, where Foundation can't tell.
///
/// On Apple platforms nothing is set here, and `Locale.app` and `Calendar.app` are the current ones. On Android
/// `Locale.current` is always `en_001`, so the app reads the languages from Java and passes them to `use(_:)`
/// at launch and after a change. Code that shows dates, names or numbers takes `Locale.app` and `Calendar.app`.
public enum AppLocale {
    // MARK: - Public Variables

    /// What the platform reported; `nil` if Foundation's own current locale applies.
    public static var settings: Settings? { store.value }

    // MARK: - Public Methods

    /// Sets what `Locale.app` and `Calendar.app` follow.
    ///
    /// A change posts `NSLocale.currentLocaleDidChangeNotification`, which the date formatter and the app calendar
    /// observe. `nil` goes back to Foundation's current locale.
    public static func use(_ settings: Settings?) {
        guard store.replace(with: settings) else { return }
        NotificationCenter.default.post(name: NSLocale.currentLocaleDidChangeNotification, object: nil)
    }

    // MARK: - Private Variables

    private static let store = Store()
}

public extension AppLocale {
    /// The formatting locale and first weekday derived from the app's and the device's language tags.
    struct Settings: Equatable, Sendable {
        // MARK: - Public Variables

        public let locale: Locale
        /// 1 is Sunday, as in `Calendar.firstWeekday`.
        public let firstWeekday: Int

        // MARK: - Constructors

        /// - Parameters:
        ///   - appLanguageTag: The language the app runs in (BCP 47), which a per-app language setting changes.
        ///   - deviceLanguageTag: The device's first language (BCP 47). Its region sets the first weekday, and
        ///     completes an app language that names none.
        public init(
            appLanguageTag: String,
            deviceLanguageTag: String
        ) {
            let device = Locale(identifier: deviceLanguageTag)
            var components = Locale.Components(identifier: appLanguageTag)
            Self.matchTranslations(&components.languageComponents)
            // Not `components.region`: that one overrides the region the language already names.
            if components.languageComponents.region == nil {
                components.languageComponents.region = device.region
            }
            self.locale = Locale(components: components)

            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = device
            self.firstWeekday = calendar.firstWeekday
        }

        // MARK: - Private Variables

        private enum Constants {
            static let fallbackLanguage = "en"
            static let serbian = "sr"
            static let serbianScript = "Latn"
        }
    }
}

public extension Locale {
    /// The locale to show dates, names and numbers in.
    static var app: Locale {
        AppLocale.settings?.locale ?? .current
    }
}

public extension Calendar {
    /// The current calendar with `Locale.app` and the device region's first weekday.
    static var app: Calendar {
        var calendar = Calendar.current
        if let settings = AppLocale.settings {
            calendar.locale = settings.locale
            calendar.firstWeekday = settings.firstWeekday
        }
        return calendar
    }
}

// MARK: - Private Methods

private extension AppLocale.Settings {
    /// Keeps names and numbers in the language of the texts, as iOS does.
    ///
    /// A language the app isn't translated into shows English texts, and Serbian ones are in Latin script only.
    /// The region stays.
    static func matchTranslations(_ language: inout Locale.Language.Components) {
        let translated = AppLanguage.curated.compactMap(\.locale.language.languageCode?.identifier)
        let code = language.languageCode?.identifier ?? ""
        if !translated.contains(code) {
            language.languageCode = Locale.LanguageCode(Constants.fallbackLanguage)
            language.script = nil
        } else if code == Constants.serbian {
            language.script = Locale.Script(Constants.serbianScript)
        }
    }
}

private extension AppLocale {
    /// The settings behind a lock: formatters read them off the main thread too.
    final class Store: @unchecked Sendable {
        // MARK: - Public Variables

        var value: Settings? {
            lock.lock()
            defer { lock.unlock() }
            return stored
        }

        // MARK: - Public Methods

        /// Whether the value changed.
        func replace(with settings: Settings?) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            guard settings != stored else { return false }
            stored = settings
            return true
        }

        // MARK: - Private Variables

        private var stored: Settings?
        private let lock = NSLock()
    }
}
