import CoreUtilities
import Foundation

/// A curated list of speech-recognition locales targeted at US, European, and Eastern-European markets.
///
/// At runtime, call ``available(supported:)`` to obtain only the locales the device can recognize.
public enum VoiceRecognitionLanguage {

    // MARK: - Sentinel

    /// Raw value stored in UserDefaults when the user wants to follow the device language.
    public static let defaultIdentifier = "default"

    // MARK: - Curated catalog

    /// Full curated list of candidate locales (not filtered by device support).
    public static let all: [Locale] = [
        Locale(identifier: "en-US"),
        Locale(identifier: "en-GB"),
        Locale(identifier: "en-AU"),
        Locale(identifier: "en-CA"),
        Locale(identifier: "en-IE"),

        Locale(identifier: "de-DE"),
        Locale(identifier: "de-AT"),
        Locale(identifier: "de-CH"),

        Locale(identifier: "es-ES"),
        Locale(identifier: "es-US"),
        Locale(identifier: "es-MX"),

        Locale(identifier: "it-IT"),
        Locale(identifier: "it-CH"),

        Locale(identifier: "fr-FR"),
        Locale(identifier: "fr-CA"),
        Locale(identifier: "fr-BE"),
        Locale(identifier: "fr-CH"),

        Locale(identifier: "pt-PT"),
        Locale(identifier: "pt-BR"),

        Locale(identifier: "nl-NL"),
        Locale(identifier: "nl-BE"),

        // Nordic locales:
        Locale(identifier: "sv-SE"),
        Locale(identifier: "nb-NO"),
        Locale(identifier: "da-DK"),
        Locale(identifier: "fi-FI"),

        // Greek / Turkish locales:
        Locale(identifier: "el-GR"),
        Locale(identifier: "tr-TR"),

        // Eastern European locales:
        Locale(identifier: "ru-RU"),
        Locale(identifier: "pl-PL"),
        Locale(identifier: "cs-CZ"),
        Locale(identifier: "sk-SK"),
        Locale(identifier: "uk-UA"),
        Locale(identifier: "ro-RO"),
        Locale(identifier: "hu-HU"),
        Locale(identifier: "bg-BG"),
        Locale(identifier: "hr-HR"),
        Locale(identifier: "sr-RS"),
    ]

    // MARK: - Runtime filtering

    /// Returns the locales from ``all`` that the platform's recognizer supports.
    ///
    /// - Parameter supported: The recognizer's locales; `nil` when the platform can't list them, and then every
    ///   curated locale is offered.
    public static func available(supported: [Locale]?) -> [Locale] {
        guard let supported else { return all }
        let identifiers = Set(supported.map(\.identifier))
        return all.filter { identifiers.contains($0.identifier) }
    }

    // MARK: - Effective locale resolution

    /// Resolves the stored preference string to a concrete `Locale`.
    ///
    /// - Parameters:
    ///   - stored: The raw string from UserDefaults (`"default"` or a BCP-47 identifier).
    ///   - available: The locales the picker offers.
    ///   - deviceLocale: The device's locale, which can't come from `Locale.current` on Android.
    /// - Returns: `deviceLocale` when `stored` is `nil`, `"default"` or not in `available`; otherwise the stored
    ///   locale.
    public static func resolve(
        stored: String?,
        available: [Locale],
        deviceLocale: Locale
    ) -> Locale {
        guard let stored, stored != defaultIdentifier, !stored.isEmpty else {
            return deviceLocale
        }
        return available.first { $0.identifier == stored } ?? deviceLocale
    }

    // MARK: - Display helpers

    /// Returns a user-facing display name for a locale using the current app language.
    ///
    /// Example: `Locale(identifier: "ru-RU")` → `"Russian (Russia)"`
    public static func displayName(for locale: Locale) -> String {
        Locale.app.localizedString(forIdentifier: locale.identifier)
            ?? locale.identifier
    }

    /// Returns the locale's own native display name (shown as subtitle).
    ///
    /// Example: `Locale(identifier: "ru-RU")` → `"русский (Россия)"`
    public static func nativeDisplayName(for locale: Locale) -> String {
        locale.localizedString(forIdentifier: locale.identifier)
            ?? locale.identifier
    }
}
