import Foundation

/// Ranked icon search over the localized names and keywords in `IconMetadata-<locale>.json`.
///
/// The query is normalized (lowercase, no diacritics) and split into words; every word must match.
/// Order: matches in the app language before English-only matches, then by tier (exact name or phrase,
/// keyword word, name word, prefix of 3+ letters, one typo in 5+ letters), then icons whose name holds
/// the query, then the position of the matching keyword, then catalogue order.
public final class IconSearch: @unchecked Sendable {
    // MARK: - Public Variables

    /// Search over the catalogue bundled with this module.
    public static let shared = IconSearch(catalog: .shared)

    public let catalog: IconCatalog

    // MARK: - Constructors

    public init(catalog: IconCatalog) {
        self.catalog = catalog
    }

    // MARK: - Public Methods

    /// Icon ids matching `query` in `language` (falling back to English), best first. Empty for a blank query.
    public func results(
        for query: String,
        language: String
    ) -> [String] {
        let phrase = IconText.normalized(query).trimmingCharacters(in: .whitespacesAndNewlines)
        let words = IconText.words(query)
        guard !words.isEmpty else { return [] }

        var ranked: [(key: RankKey, iconId: String)] = []
        var seen = Set<String>()
        for (languageRank, searchLanguage) in searchLanguages(for: language).enumerated() {
            for entry in entries(for: searchLanguage) where !seen.contains(entry.iconId) {
                guard let tier = tier(of: entry, phrase: phrase, words: words) else { continue }
                seen.insert(entry.iconId)
                let key = RankKey(
                    languageRank: languageRank,
                    tier: tier.rawValue,
                    nameMiss: words.allSatisfy(entry.nameContains) ? 0 : 1,
                    keywordIndex: words.map(entry.keywordIndex).min() ?? Int.max,
                    position: entry.position
                )
                ranked.append((key, entry.iconId))
            }
        }
        return ranked.sorted { $0.key < $1.key }.map(\.iconId)
    }

    /// The normalized entries of every catalogue icon in `language`, in catalogue order. Built once per
    /// language.
    func entries(for language: String) -> [IconSearchEntry] {
        lock.lock()
        defer { lock.unlock() }
        if let cached = entriesByLanguage[language] {
            return cached
        }
        var entries: [IconSearchEntry] = []
        for section in catalog.sections {
            for iconId in section.iconIds {
                guard let metadata = catalog.metadata(for: iconId, language: language) else { continue }
                entries.append(
                    IconSearchEntry(
                        iconId: iconId,
                        section: section.section,
                        position: entries.count,
                        metadata: metadata
                    )
                )
            }
        }
        entriesByLanguage[language] = entries
        return entries
    }

    /// `language`, then English unless it already is English.
    func searchLanguages(for language: String) -> [String] {
        IconCatalog.baseLanguage(of: language) == Constants.english ? [language] : [language, Constants.english]
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var entriesByLanguage: [String: [IconSearchEntry]] = [:]

    // MARK: - Constants

    private enum Constants {
        static let english = "en"
    }
}

// MARK: - Private Methods

private extension IconSearch {
    struct RankKey: Comparable {
        let languageRank: Int
        let tier: Int
        let nameMiss: Int
        let keywordIndex: Int
        let position: Int

        static func < (lhs: RankKey, rhs: RankKey) -> Bool {
            (lhs.languageRank, lhs.tier, lhs.nameMiss, lhs.keywordIndex, lhs.position)
                < (rhs.languageRank, rhs.tier, rhs.nameMiss, rhs.keywordIndex, rhs.position)
        }
    }

    /// The whole phrase's tier, else the weakest tier among the words (every word must match).
    func tier(
        of entry: IconSearchEntry,
        phrase: String,
        words: [String]
    ) -> IconMatchTier? {
        if let phraseTier = entry.phraseTier(phrase) {
            return phraseTier
        }
        var weakest = IconMatchTier.exact
        for word in words {
            guard let tier = entry.wordTier(word) else { return nil }
            weakest = max(weakest, tier)
        }
        return weakest
    }
}
