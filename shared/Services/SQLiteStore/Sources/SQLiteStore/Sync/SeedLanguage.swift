import Foundation

/// Picks the language of a default category or account name.
///
/// It is the first preferred language the seed file has, matched the way the app picks its own
/// localization (language and region, then the language alone), else English. "pt-BR" gets the Brazilian name, "pt-PT" the European one, "en-GB" the English
/// one, "sr-Latn-RS" the Serbian Latin one, and an uncovered language such as Japanese is skipped for the
/// next preference.
enum SeedLanguage {
    // MARK: - Public Variables

    /// The language every seed entry has.
    static let fallback = "en"

    // MARK: - Public Methods

    /// - Parameters:
    ///   - preferences: BCP 47 identifiers, most preferred first ("pt-BR", "de_CH", "fil").
    ///   - available: the languages a seed entry has ("en", "pt", "pt-BR").
    static func resolve(
        preferences: [String],
        available: Set<String>
    ) -> String {
        for preference in preferences {
            if let match = match(preference, in: available) {
                return match
            }
        }
        return fallback
    }

    // MARK: - Constants

    private enum Constants {
        /// Language codes the seed files keep under another code: generic Norwegian is Bokmål.
        static let aliases = ["no": "nb"]
    }
}

// MARK: - Private Methods

private extension SeedLanguage {
    static func match(
        _ identifier: String,
        in available: Set<String>
    ) -> String? {
        let language = Locale.Language(identifier: identifier.replacingOccurrences(of: "_", with: "-"))
        guard let code = language.languageCode?.identifier else { return nil }
        let base = Constants.aliases[code] ?? code
        if let region = language.region?.identifier, available.contains("\(base)-\(region)") {
            return "\(base)-\(region)"
        }
        if let script = language.script?.identifier, available.contains("\(base)-\(script)") {
            return "\(base)-\(script)"
        }
        return available.contains(base) ? base : nil
    }
}
