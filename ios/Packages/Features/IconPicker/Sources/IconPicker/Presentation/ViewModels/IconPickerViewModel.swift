import Assets
import Foundation
import IconPickerApi
import Icons

/// State of the icon picker sheet: Suggested, Recently used and the catalogue sections, the ranked
/// search results, and the selection. Tapping a tile only selects; the sheet applies the selection on ✓.
@MainActor
final class IconPickerViewModel: ObservableObject {
    /// A group of tiles under a header, laid out in rows of `columns` icons.
    struct Section: Identifiable, Equatable {
        enum Kind: Hashable {
            case suggested
            case recentlyUsed
            case catalog(IconSection)
        }

        let kind: Kind
        let title: String
        let rows: [Row]

        var id: Kind {
            kind
        }

        var iconIds: [String] {
            rows.flatMap(\.iconIds)
        }
    }

    /// One row of tiles. The id is unique across sections, so the sheet can scroll to it.
    struct Row: Identifiable, Equatable {
        let id: String
        let iconIds: [String]
    }

    /// Stable names of the sections that aren't catalogue sections (row ids, UI-test identifiers).
    enum SectionIdentifier {
        static let suggested = "suggested"
        static let recentlyUsed = "recent"
        static let search = "search"
    }

    // MARK: - Public Variables

    /// Tiles per row.
    static let columns = 5

    @Published private(set) var selectedIconId: String
    @Published var searchText = "" {
        didSet { updateSearchResults() }
    }
    @Published private(set) var sections: [Section] = []
    @Published private(set) var searchResults: [Row] = []
    @Published private(set) var searchResultCount = 0
    /// The chip of the section the user jumped to last.
    @Published private(set) var activeChip: Section.Kind?

    let request: IconPickerRequest

    /// Sections a chip can jump to: Suggested and the catalogue sections.
    var chipSections: [Section] {
        sections.filter { $0.kind != .recentlyUsed }
    }

    var isSearching: Bool {
        !trimmedSearchText.isEmpty
    }

    var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// ✓ is enabled once the selection differs from the form's icon.
    var isConfirmEnabled: Bool {
        selectedIconId != request.currentIconId
    }

    /// The name in the preview card: the form's name, or the selected icon's name while it's empty.
    var previewName: String {
        let name = request.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? iconName(for: selectedIconId) : name
    }

    /// The row to scroll to on open: the current icon in its catalogue section, when Suggested and
    /// Recently used don't show it. `nil` otherwise.
    private(set) var initialScrollTarget: String?

    // MARK: - Constructors

    init(
        request: IconPickerRequest,
        search: IconSearch = .shared,
        suggester: IconSuggester = .shared
    ) {
        self.request = request
        self.search = search
        self.suggester = suggester
        self.selectedIconId = request.currentIconId
    }

    // MARK: - Public Methods

    /// Builds the sections once; call when the sheet appears.
    func load() {
        guard sections.isEmpty else { return }
        let catalog = search.catalog
        var sections: [Section] = []

        let suggested = suggester.suggestions(
            for: request.suggestionName,
            context: request.suggestionContext,
            language: request.language
        )
        if !suggested.isEmpty {
            sections.append(makeSection(.suggested, title: Strings.IconPicker.suggested, iconIds: suggested))
        }

        let recent = request.recentIconIds
            .filter(catalog.contains)
            .prefix(Self.columns)
        if !recent.isEmpty {
            sections.append(makeSection(.recentlyUsed, title: Strings.IconPicker.recentlyUsed, iconIds: Array(recent)))
        }

        for section in request.sectionOrder.sections {
            guard let iconIds = catalog.sections.first(where: { $0.section == section })?.iconIds else { continue }
            sections.append(makeSection(.catalog(section), title: section.title, iconIds: iconIds))
        }

        self.sections = sections
        activeChip = chipSections.first?.kind
        initialScrollTarget = scrollTarget(in: sections)
    }

    func select(_ iconId: String) {
        selectedIconId = iconId
    }

    func activateChip(_ kind: Section.Kind) {
        activeChip = kind
    }

    /// The localized icon name, also the tile's VoiceOver label.
    func iconName(for iconId: String) -> String {
        search.catalog.metadata(for: iconId, language: request.language)?.name ?? iconId
    }

    // MARK: - Private Variables

    private let search: IconSearch
    private let suggester: IconSuggester
}

// MARK: - Private Methods

private extension IconPickerViewModel {
    func makeSection(
        _ kind: Section.Kind,
        title: String,
        iconIds: [String]
    ) -> Section {
        Section(kind: kind, title: title, rows: makeRows(iconIds, idPrefix: rowIdPrefix(for: kind)))
    }

    func makeRows(
        _ iconIds: [String],
        idPrefix: String
    ) -> [Row] {
        stride(from: 0, to: iconIds.count, by: Self.columns).map { start in
            Row(
                id: "\(idPrefix)-\(start / Self.columns)",
                iconIds: Array(iconIds[start..<min(start + Self.columns, iconIds.count)])
            )
        }
    }

    func rowIdPrefix(for kind: Section.Kind) -> String {
        switch kind {
        case .suggested: SectionIdentifier.suggested
        case .recentlyUsed: SectionIdentifier.recentlyUsed
        case .catalog(let section): section.rawValue
        }
    }

    func scrollTarget(in sections: [Section]) -> String? {
        let current = request.currentIconId
        let shownAtTop = sections
            .filter { $0.kind == .suggested || $0.kind == .recentlyUsed }
            .contains { $0.iconIds.contains(current) }
        guard !shownAtTop else { return nil }
        return sections
            .first { if case .catalog = $0.kind { $0.iconIds.contains(current) } else { false } }?
            .rows
            .first { $0.iconIds.contains(current) }?
            .id
    }

    func updateSearchResults() {
        guard isSearching else {
            searchResults = []
            searchResultCount = 0
            return
        }
        let results = search.results(for: trimmedSearchText, language: request.language)
        searchResultCount = results.count
        searchResults = makeRows(results, idPrefix: SectionIdentifier.search)
    }
}
