import Icons
import NaturalLanguage

/// Base forms of words from `NLTagger`, for the languages that Apple has lemmas for.
struct NLWordLemmatizer: WordLemmatizing {
    // MARK: - Public Methods

    func lemmas(
        in text: String,
        languageCode: String
    ) -> [String: String] {
        let language = NLLanguage(rawValue: languageCode)
        guard NLTagger.availableTagSchemes(for: .word, language: language).contains(.lemma) else {
            return [:]
        }
        let tagger = NLTagger(tagSchemes: [.lemma])
        tagger.string = text
        let range = text.startIndex..<text.endIndex
        tagger.setLanguage(language, range: range)

        var lemmas: [String: String] = [:]
        tagger.enumerateTags(
            in: range,
            unit: .word,
            scheme: .lemma,
            options: [.omitWhitespace, .omitPunctuation]
        ) { tag, wordRange in
            if let tag {
                lemmas[String(text[wordRange])] = tag.rawValue
            }
            return true
        }
        return lemmas
    }
}
