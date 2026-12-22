import Foundation

/// What the form knows besides the name, used to boost suggestions.
public struct IconSuggestionContext: Equatable, Sendable {
    // MARK: - Public Variables

    /// The parent category's icon: its section is boosted.
    public let parentIconId: String?
    /// Income categories boost the Finance section.
    public let isIncome: Bool
    /// Icons of the other categories at the same level.
    public let siblingIconIds: [String]

    // MARK: - Constructors

    public init(
        parentIconId: String? = nil,
        isIncome: Bool = false,
        siblingIconIds: [String] = []
    ) {
        self.parentIconId = parentIconId
        self.isIncome = isIncome
        self.siblingIconIds = siblingIconIds
    }
}

/// Suggests icons for a category or account name, on device and offline.
///
/// The name is split into words; filler words (`IconStopWords.json`) are dropped and each word is also
/// tried in its base form where the installed ``WordLemmatizing`` has lemmas for the language. Icons score
/// points for the whole name and for every word, with the tiers of `IconSearch`; English matches count half.
/// Matching icons in the parent's section, Finance icons for income, and icons of siblings get a boost.
/// Brand logos match only by their own name.
public final class IconSuggester: @unchecked Sendable {
    // MARK: - Public Variables

    /// Suggestions over the catalogue bundled with this module.
    public static let shared = IconSuggester(search: .shared)

    /// How many suggestions `suggestions(for:context:language:limit:)` returns by default.
    public static let defaultLimit = 10

    /// The lemmatizer in use now.
    var currentLemmatizer: any WordLemmatizing {
        lemmatizerLock.lock()
        defer { lemmatizerLock.unlock() }
        return lemmatizer
    }

    // MARK: - Constructors

    /// `lemmatizer` finds base forms; without one, words are matched as typed.
    public init(
        search: IconSearch,
        lemmatizer: (any WordLemmatizing)? = nil
    ) {
        self.search = search
        self.lemmatizer = lemmatizer ?? NoWordLemmatizer()
    }

    // MARK: - Public Methods

    /// Up to `limit` icon ids for `name` in `language`, best first. Empty when nothing matches.
    public func suggestions(
        for name: String,
        context: IconSuggestionContext = IconSuggestionContext(),
        language: String,
        limit: Int = IconSuggester.defaultLimit
    ) -> [String] {
        let candidates = wordCandidates(in: name, language: language)
        return scores(for: candidates, context: context, language: language)
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map(\.key)
    }

    /// Finds base forms with `lemmatizer` from now on.
    ///
    /// Call it once at launch, before suggestions are made. Tests make their own ``IconSuggester`` instead of
    /// changing ``shared``, because test classes run in parallel.
    public func use(_ lemmatizer: any WordLemmatizing) {
        lemmatizerLock.lock()
        defer { lemmatizerLock.unlock() }
        self.lemmatizer = lemmatizer
    }

    // MARK: - Private Variables

    private let search: IconSearch
    private var lemmatizer: any WordLemmatizing
    private let lemmatizerLock = NSLock()

    // MARK: - Constants

    private enum Constants {
        static let points: [IconMatchTier: Double] = [
            .exact: 100, .keyword: 80, .name: 70, .prefix: 30, .typo: 20
        ]
        static let englishWeight = 0.5
        static let parentSectionBoost = 15.0
        static let incomeFinanceBoost = 15.0
        static let siblingBoost = 10.0
        static let wordSeparator = " "
    }
}

// MARK: - Private Methods

private extension IconSuggester {
    /// A word of the name with its base form, if different.
    struct WordCandidate {
        let forms: [String]
    }

    struct Score: Comparable {
        let points: Double
        let nameMiss: Int
        let keywordIndex: Int
        let position: Int

        /// Higher points first.
        ///
        /// On a tie, the icon whose matching keyword comes earlier (keywords are curated most relevant first,
        /// so "Food" picks cutlery over food delivery), then a name match, then catalogue order.
        static func > (lhs: Score, rhs: Score) -> Bool {
            if lhs.points != rhs.points {
                return lhs.points > rhs.points
            }
            return (lhs.keywordIndex, lhs.nameMiss, lhs.position) < (rhs.keywordIndex, rhs.nameMiss, rhs.position)
        }

        static func < (lhs: Score, rhs: Score) -> Bool {
            rhs > lhs
        }
    }

    func wordCandidates(
        in name: String,
        language: String
    ) -> [WordCandidate] {
        let stopWords = search.catalog.stopWords(language: language)
        let lemmas = lemmas(in: name, language: language)
        return IconText.words(name)
            .filter { !stopWords.contains($0) }
            .map { word in
                let lemma = lemmas[word].flatMap { stopWords.contains($0) ? nil : $0 }
                return WordCandidate(forms: [word] + (lemma.map { [$0] } ?? []))
            }
    }

    /// The base forms of the name's words, normalized like the words, where they differ.
    func lemmas(
        in name: String,
        language: String
    ) -> [String: String] {
        lemmatizerLock.lock()
        let lemmatizer = lemmatizer
        lemmatizerLock.unlock()
        var lemmas: [String: String] = [:]
        for (word, lemma) in lemmatizer.lemmas(in: name, languageCode: IconCatalog.baseLanguage(of: language)) {
            let normalizedWord = IconText.normalized(word)
            let normalizedLemma = IconText.normalized(lemma)
            if !normalizedLemma.isEmpty, normalizedLemma != normalizedWord {
                lemmas[normalizedWord] = normalizedLemma
            }
        }
        return lemmas
    }

    func scores(
        for candidates: [WordCandidate],
        context: IconSuggestionContext,
        language: String
    ) -> [String: Score] {
        guard !candidates.isEmpty else { return [:] }
        let phrase = candidates.compactMap(\.forms.first).joined(separator: Constants.wordSeparator)
        let words = candidates.compactMap(\.forms.first)

        var scores: [String: Score] = [:]
        for (languageRank, searchLanguage) in search.searchLanguages(for: language).enumerated() {
            let weight = languageRank == 0 ? 1 : Constants.englishWeight
            for entry in search.entries(for: searchLanguage) {
                let points = matchPoints(of: entry, phrase: phrase, candidates: candidates) * weight
                guard points > 0, points > scores[entry.iconId]?.points ?? 0 else { continue }
                scores[entry.iconId] = Score(
                    points: points,
                    nameMiss: words.contains(where: entry.nameWords.contains) ? 0 : 1,
                    keywordIndex: words.map(entry.keywordIndex).min() ?? Int.max,
                    position: entry.position
                )
            }
        }
        return applyBoosts(to: scores, context: context, language: language)
    }

    func matchPoints(
        of entry: IconSearchEntry,
        phrase: String,
        candidates: [WordCandidate]
    ) -> Double {
        var points = entry.phraseTier(phrase, brandsByNameOnly: true).flatMap { Constants.points[$0] } ?? 0
        for candidate in candidates {
            let best = candidate.forms
                .compactMap { entry.wordTier($0, brandsByNameOnly: true) }
                .min()
            points += best.flatMap { Constants.points[$0] } ?? 0
        }
        return points
    }

    func applyBoosts(
        to scores: [String: Score],
        context: IconSuggestionContext,
        language: String
    ) -> [String: Score] {
        let entries = search.entries(for: language)
        let sectionById = Dictionary(entries.map { ($0.iconId, $0.section) }) { first, _ in first }
        let parentSection = context.parentIconId.flatMap { sectionById[$0] }
        let siblings = Set(context.siblingIconIds)

        return scores.reduce(into: [:]) { result, item in
            var boost = 0.0
            let section = sectionById[item.key]
            if let parentSection, section == parentSection {
                boost += Constants.parentSectionBoost
            }
            if context.isIncome, section == .finance {
                boost += Constants.incomeFinanceBoost
            }
            if siblings.contains(item.key) {
                boost += Constants.siblingBoost
            }
            let score = item.value
            result[item.key] = Score(
                points: score.points + boost,
                nameMiss: score.nameMiss,
                keywordIndex: score.keywordIndex,
                position: score.position
            )
        }
    }
}
