/// Finds the base forms (lemmas) of words, so "cars" can match the icon for "car".
///
/// The platform decides which languages it knows. Where it knows none, suggestions use the words as typed.
public protocol WordLemmatizing: Sendable {
    /// The base form of each word in `text` that has a different one, keyed by the word as it appears.
    ///
    /// Returns an empty dictionary when the platform has no lemmas for `languageCode`.
    ///
    /// - Parameter languageCode: The language without its region, such as `"en"` for en-GB.
    func lemmas(
        in text: String,
        languageCode: String
    ) -> [String: String]
}

/// The lemmatizer that knows no words.
struct NoWordLemmatizer: WordLemmatizing {
    func lemmas(
        in text: String,
        languageCode: String
    ) -> [String: String] {
        [:]
    }
}
