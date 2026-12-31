import Foundation

/// Represents a UI language option the user can choose in Settings.
///
/// iOS keeps the choice in `UserDefaults.standard["AppleLanguages"]`, Android in its per-app language setting.
/// The change takes effect after the app is restarted.
public struct AppLanguage: Identifiable, Hashable {
    /// BCP-47 locale identifier (e.g. `"de-DE"`) or `"system"` for the device default.
    public let id: String

    public let locale: Locale

    /// Display name in the current app language (e.g. "German").
    public var displayName: String {
        guard id != "system" else {
            return Locale.current.localizedString(forIdentifier: Locale.current.identifier)
                ?? Locale.current.identifier
        }
        return Locale.current.localizedString(forIdentifier: id) ?? id
    }

    /// Native name in the target language itself (e.g. "Deutsch").
    public var nativeName: String {
        guard id != "system" else { return displayName }
        return locale.localizedString(forIdentifier: id) ?? id
    }

    public init(id: String, locale: Locale) {
        self.id = id
        self.locale = locale
    }

    // MARK: - Sentinel

    /// Represents "follow device language" — removes any override.
    public static let system = AppLanguage(id: "system", locale: .autoupdatingCurrent)

    // MARK: - Curated catalog

    /// Full curated list of candidate UI locales (not filtered by bundle availability).
    public static let curated: [AppLanguage] = [
        "en-US", "en-GB",
        "de-DE",
        "es-ES",
        "fr-FR",
        "it-IT",
        "pt-PT", "pt-BR",
        "nl-NL",
        "sv-SE",
        "nb-NO",
        "da-DK",
        "fi-FI",
        "pl-PL",
        "cs-CZ",
        "sk-SK",
        "uk-UA",
        "ru-RU",
        "ro-RO",
        "hu-HU",
        "sr-Latn"
    ].map { AppLanguage(id: $0, locale: Locale(identifier: $0)) }

    // MARK: - Runtime filtering

    /// Locales from ``curated`` that are actually available in the main app bundle.
    ///
    /// Filters by matching the BCP-47 base language code against `Bundle.main.localizations`. Android has no such
    /// bundle, and its strings come from the packages, which have every curated language.
    public static var available: [AppLanguage] {
        #if os(Android)
        return curated
        #else
        let bundleLocalizations = Set(Bundle.main.localizations)
        return curated.filter { language in
            let base = Locale(identifier: language.id).language.languageCode?.identifier
                ?? String(language.id.prefix(2))
            return bundleLocalizations.contains(base)
                || bundleLocalizations.contains(language.id)
        }
        #endif
    }
}
