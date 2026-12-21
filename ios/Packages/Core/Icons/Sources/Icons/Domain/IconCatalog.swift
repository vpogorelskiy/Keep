import Foundation

/// The category icon catalogue: ordered sections of bare icon ids (`IconCatalog.json`) and each icon's
/// localized name and keywords (`IconMetadata-<locale>.json`).
///
/// Images live in the `Colorful` namespace of `ColorfulIcons.xcassets`; use `imageName(for:)` to load
/// one. Ids are stored bare in user data (`"salad"`). The namespace keeps them apart from SF Symbols
/// in the asset lookup, but many ids share a name with an SF Symbol (`folder`, `wallet`, `car`), and
/// `CatalogOrSystemIcon` prefers the catalogue. Use catalogue ids (`CatalogIconID`) for user data and
/// `Image(systemName:)` for app chrome.
public final class IconCatalog: @unchecked Sendable {
    /// One section and its icon ids, in catalogue order.
    public struct Section: Equatable, Sendable {
        public let section: IconSection
        public let iconIds: [String]
    }

    // MARK: - Public Variables

    /// The catalogue bundled with this module.
    public static let shared = IconCatalog(bundle: .module)

    /// Sections in catalogue order.
    public let sections: [Section]

    /// The language the app's UI runs in (`"de"`, `"en-GB"`, `"pt-BR"`), for metadata, search and
    /// suggestions. Follows the in-app language setting, which sets the main bundle's localization.
    public static var appLanguage: String {
        #if os(Android)
        // `Bundle` has no `preferredLocalizations` outside Apple platforms.
        Locale.current.language.languageCode?.identifier ?? Constants.fallbackLanguage
        #else
        Bundle.main.preferredLocalizations.first ?? Constants.fallbackLanguage
        #endif
    }

    // MARK: - Constructors

    init(bundle: Bundle) {
        self.bundle = bundle
        self.sections = Self.loadSections(bundle: bundle)
        self.iconIds = Set(sections.flatMap(\.iconIds))
        self.brandIconIds = Set(sections.filter { $0.section == .brands }.flatMap(\.iconIds))
        self.stopWordsByLanguage = Self.loadStopWords(bundle: bundle)
    }

    // MARK: - Public Methods

    /// The asset name of a catalogue icon, e.g. `"Colorful/salad"`.
    public static func imageName(for iconId: String) -> String {
        Constants.assetNamespace + iconId
    }

    /// Whether `iconId` is part of the catalogue.
    public func contains(_ iconId: String) -> Bool {
        iconIds.contains(iconId)
    }

    /// Whether `iconId` is a brand logo (shown in its own section, never used in default data).
    public func isBrand(_ iconId: String) -> Bool {
        brandIconIds.contains(iconId)
    }

    /// The icon's name and keywords in `language` (e.g. `"de"`, `"en-GB"`, `"pt-BR"`).
    ///
    /// Falls back from a regional language to its base language and then to English, so regional files
    /// only need the icons whose words differ.
    public func metadata(for iconId: String, language: String) -> IconMetadata? {
        for locale in Self.fallbackChain(for: language) {
            if let metadata = metadataTable(for: locale)?[iconId] {
                return metadata
            }
        }
        return nil
    }

    /// `"pt-BR"` → `"pt"`, `"de_DE"` → `"de"`.
    static func baseLanguage(of language: String) -> String {
        String(language.prefix { $0 != "-" && $0 != "_" })
    }

    /// Filler words of `language` (normalized) that never identify an icon, from `IconStopWords.json`.
    func stopWords(language: String) -> Set<String> {
        stopWordsByLanguage[Self.baseLanguage(of: language)] ?? []
    }

    // MARK: - Private Variables

    private let bundle: Bundle
    private let iconIds: Set<String>
    private let brandIconIds: Set<String>
    private let lock = NSLock()
    private var metadataByLocale: [String: [String: IconMetadata]?] = [:]
    private let stopWordsByLanguage: [String: Set<String>]

    // MARK: - Constants

    private enum Constants {
        static let assetNamespace = "Colorful/"
        static let catalogResource = "IconCatalog"
        static let metadataResourcePrefix = "IconMetadata-"
        static let metadataSubdirectory = "IconMetadata"
        static let jsonExtension = "json"
        static let fallbackLanguage = "en"
        static let stopWordsResource = "IconStopWords"
    }
}

// MARK: - Private Methods

private extension IconCatalog {
    struct CatalogFile: Decodable {
        struct SectionEntry: Decodable {
            let id: IconSection
            let icons: [String]
        }

        let sections: [SectionEntry]
    }

    struct MetadataFile: Decodable {
        let locale: String
        let icons: [String: IconMetadata]
    }

    struct StopWordsFile: Decodable {
        let languages: [String: [String]]
    }

    static func loadSections(bundle: Bundle) -> [Section] {
        guard
            let url = bundle.url(forResource: Constants.catalogResource, withExtension: Constants.jsonExtension),
            let data = try? Data(contentsOf: url),
            let file = try? JSONDecoder().decode(CatalogFile.self, from: data)
        else {
            return []
        }
        return file.sections.map { Section(section: $0.id, iconIds: $0.icons) }
    }

    static func loadStopWords(bundle: Bundle) -> [String: Set<String>] {
        guard
            let url = bundle.url(forResource: Constants.stopWordsResource, withExtension: Constants.jsonExtension),
            let data = try? Data(contentsOf: url),
            let file = try? JSONDecoder().decode(StopWordsFile.self, from: data)
        else {
            return [:]
        }
        return file.languages.mapValues { Set($0.map(IconText.normalized)) }
    }

    /// `"pt-BR"` → `["pt-BR", "pt", "en"]`, `"de_DE"` → `["de-DE", "de", "en"]`.
    static func fallbackChain(for language: String) -> [String] {
        let normalized = language.replacingOccurrences(of: "_", with: "-")
        let base = baseLanguage(of: normalized)
        var chain: [String] = []
        for candidate in [normalized, base, Constants.fallbackLanguage] where !chain.contains(candidate) {
            chain.append(candidate)
        }
        return chain
    }

    func metadataTable(for locale: String) -> [String: IconMetadata]? {
        lock.lock()
        defer { lock.unlock() }
        if let cached = metadataByLocale[locale] {
            return cached
        }
        let table = loadMetadataTable(for: locale)
        metadataByLocale[locale] = .some(table)
        return table
    }

    func loadMetadataTable(for locale: String) -> [String: IconMetadata]? {
        let name = Constants.metadataResourcePrefix + locale
        let url = bundle.url(forResource: name, withExtension: Constants.jsonExtension)
            ?? bundle.url(
                forResource: name,
                withExtension: Constants.jsonExtension,
                subdirectory: Constants.metadataSubdirectory
            )
        guard
            let url,
            let data = try? Data(contentsOf: url),
            let file = try? JSONDecoder().decode(MetadataFile.self, from: data)
        else {
            return nil
        }
        return file.icons
    }
}
