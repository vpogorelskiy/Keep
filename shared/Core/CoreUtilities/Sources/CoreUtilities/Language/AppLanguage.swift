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
            return Locale.app.localizedString(forIdentifier: Locale.app.identifier)
                ?? Locale.app.identifier
        }
        return Locale.app.localizedString(forIdentifier: id) ?? id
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

    // MARK: - Translations

    /// The translation that an app running in `locale` shows, named as in the string catalogs: `"de"`, `"pt-BR"`,
    /// `"sr-Latn"`. English for a language the app isn't translated into.
    ///
    /// Android only: on Apple platforms the bundle's `preferredLocalizations` has it.
    public static func translation(for locale: Locale = .app) -> String {
        let code = locale.language.languageCode?.identifier ?? Constants.fallback
        let candidates = [locale.language.region.map { "\(code)-\($0.identifier)" }, code, "\(code)-Latn"]
        return candidates.compactMap { $0 }.first(where: Constants.translations.contains) ?? Constants.fallback
    }

    /// The id in ``curated`` for a language tag of the system: `"de"` is `"de-DE"`, `"en"` is `"en-US"`. A tag of a
    /// language the app isn't translated into comes back as it is.
    ///
    /// Android's own language settings offer the catalogs' tags, not the ids of ``curated``.
    public static func curatedId(for tag: String) -> String {
        guard !curated.contains(where: { $0.id == tag }) else { return tag }
        let locale = Locale(identifier: tag)
        let match = curated.first {
            $0.locale.language.languageCode == locale.language.languageCode
                && translation(for: $0.locale) == translation(for: locale)
        }
        return match?.id ?? tag
    }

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

    // MARK: - Constants

    private enum Constants {
        static let fallback = "en"
        /// `regional` ones keep their region or script in the catalogs, the other languages are there without it.
        static let regional: Set<String> = ["en-GB", "pt-BR", "sr-Latn"]
        static let translations = regional.union(
            curated.map(\.id).filter { !regional.contains($0) }.map { String($0.prefix(2)) }
        )
    }
}
