import Foundation

/// How strongly a word or phrase matches an icon, strongest first.
enum IconMatchTier: Int {
    /// The whole query is the icon's name, or a multi-word keyword.
    case exact
    /// A whole word of a keyword.
    case keyword
    /// A whole word of the icon's name.
    case name
    /// The start of a name or keyword word (queries of 3+ letters).
    case prefix
    /// One letter off from a name or keyword word (queries of 5+ letters).
    case typo
}

// MARK: - Comparable

extension IconMatchTier: Comparable {
    static func < (lhs: IconMatchTier, rhs: IconMatchTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// One icon's normalized words in one language, as search and suggestions match them.
struct IconSearchEntry {
    // MARK: - Public Variables

    let iconId: String
    let section: IconSection
    /// Position in catalogue display order; the last tie-breaker.
    let position: Int
    let name: String
    let nameWords: Set<String>
    let keywords: [String]
    let keywordWords: [Set<String>]
    let allKeywordWords: Set<String>
    let allWords: Set<String>

    var isBrand: Bool {
        section == .brands
    }

    // MARK: - Constructors

    init(
        iconId: String,
        section: IconSection,
        position: Int,
        metadata: IconMetadata
    ) {
        self.iconId = iconId
        self.section = section
        self.position = position
        self.name = IconText.normalized(metadata.name)
        self.nameWords = Set(IconText.words(metadata.name))
        self.keywords = metadata.keywords.map(IconText.normalized)
        self.keywordWords = metadata.keywords.map { Set(IconText.words($0)) }
        self.allKeywordWords = keywordWords.reduce(into: Set<String>()) { $0.formUnion($1) }
        self.allWords = nameWords.union(allKeywordWords)
    }

    // MARK: - Public Methods

    /// How the whole normalized `phrase` matches this icon, or `nil`.
    ///
    /// - Parameter brandsByNameOnly: Brand logos match only their own name (suggestions shouldn't
    ///   offer Visa for "Debit card"); search still finds them by keyword.
    func phraseTier(
        _ phrase: String,
        brandsByNameOnly: Bool = false
    ) -> IconMatchTier? {
        guard !phrase.isEmpty else { return nil }
        if phrase == name {
            return .exact
        }
        if brandsByNameOnly, isBrand {
            return nil
        }
        if keywords.contains(phrase) {
            return phrase.contains(Constants.space) ? .exact : .keyword
        }
        return nil
    }

    /// How one normalized `word` matches this icon, or `nil`.
    func wordTier(
        _ word: String,
        brandsByNameOnly: Bool = false
    ) -> IconMatchTier? {
        if brandsByNameOnly, isBrand {
            return nameWords.contains(word) ? .name : nil
        }
        if allKeywordWords.contains(word) {
            return .keyword
        }
        if nameWords.contains(word) {
            return .name
        }
        if word.count >= Constants.minimumPrefixLength, allWords.contains(where: { $0.hasPrefix(word) }) {
            return .prefix
        }
        if word.count >= Constants.minimumTypoLength,
           allWords.contains(where: { $0.count >= Constants.minimumTypoTargetLength && IconText.isWithinOneEdit(word, $0) }) {
            return .typo
        }
        return nil
    }

    /// Whether `word` is, or starts, a word of the icon's name.
    func nameContains(_ word: String) -> Bool {
        nameWords.contains { $0 == word || $0.hasPrefix(word) }
    }

    /// The position of the first keyword that has `word` as a word or starts with it; curated keywords
    /// come most relevant first.
    func keywordIndex(of word: String) -> Int {
        for (index, keyword) in keywords.enumerated()
        where keywordWords[index].contains(word) || keyword.hasPrefix(word) {
            return index
        }
        return Int.max
    }

    // MARK: - Constants

    private enum Constants {
        static let space: Character = " "
        static let minimumPrefixLength = 3
        static let minimumTypoLength = 5
        static let minimumTypoTargetLength = 4
    }
}
