import Foundation
import Speech

/// A curated list of speech-recognition locales targeted at US, European, and Eastern-European markets.
///
/// At runtime, call ``VoiceRecognitionLanguage.available`` to obtain only the locales that
/// `SFSpeechRecognizer` supports on the current device/OS version.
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

    /// Locales from ``all`` that are actually supported by `SFSpeechRecognizer` on this device.
    public static var available: [Locale] {
        let supported = SFSpeechRecognizer.supportedLocales()
        return all.filter { candidate in
            supported.contains { $0.identifier == candidate.identifier }
        }
    }

    // MARK: - Effective locale resolution

    /// Resolves the stored preference string to a concrete `Locale`.
    ///
    /// - Parameter stored: The raw string from UserDefaults (`"default"` or a BCP-47 identifier).
    /// - Returns: `Locale.current` when `stored` is `nil` or `"default"`;
    ///            otherwise the matching locale from ``available``, falling back to `Locale.current`.
    public static func resolve(stored: String?) -> Locale {
        guard let stored, stored != defaultIdentifier, !stored.isEmpty else {
            return .current
        }
        return available.first { $0.identifier == stored } ?? .current
    }

    // MARK: - Display helpers

    /// Returns a user-facing display name for a locale using the current app language.
    ///
    /// Example: `Locale(identifier: "ru-RU")` → `"Russian (Russia)"`
    public static func displayName(for locale: Locale) -> String {
        Locale.current.localizedString(forIdentifier: locale.identifier)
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
