import Analytics
import Assets
import Combine
import CoreDomain
import CoreUtilities
import Foundation
import TagsApi

@MainActor
protocol TagsPickerViewModelDeps {
    var observeTagsUseCase: ObserveTagsUseCase { get }
    var createTagUseCase: CreateTagUseCase { get }
    var getRecentTagsUseCase: GetRecentTagsUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// The tag picker (Penpot "Tags" › Tag Picker).
///
/// Selected, Recent and All Tags sections, or one flat list while searching with "Add “x”" on top when no tag
/// has exactly that name. Which section a tag sits in is fixed when the picker opens, so toggling only moves
/// the checkmark; a tag created here joins Selected. No delete.
@MainActor
final class TagsPickerViewModel: ObservableObject {
    typealias Deps = TagsPickerViewModelDeps

    // MARK: - Public Variables

    /// The checked tags, sorted: what ✓ hands back.
    @Published private(set) var selection: [String]
    @Published private(set) var hasLoaded = false
    @Published var searchText = ""
    @Published var errorMessage: String?

    var selectedSection: [String] {
        selectedNames
    }

    var recentSection: [String] {
        recentNames.filter(allTags.contains)
    }

    var allSection: [String] {
        allTags.filter { !selectedNames.contains($0) && !recentNames.contains($0) }
    }

    var isSearching: Bool {
        TagName.normalized(searchText) != nil
    }

    /// Every tag (selected ones included) whose name contains the search.
    var searchResults: [String] {
        guard let query = TagName.normalized(searchText) else { return [] }
        return candidates.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    /// The search as it would be saved, when no tag has exactly that name.
    var addRowName: String? {
        guard let name = TagName.normalized(searchText), !candidates.contains(name) else { return nil }
        return name
    }

    /// No tags exist and none is selected.
    var isEmpty: Bool {
        hasLoaded && allTags.isEmpty && selectedNames.isEmpty
    }

    // MARK: - Constructors

    init(
        deps: Deps,
        selectedTags: [String]
    ) {
        self.deps = deps
        let selected = Array(Set(selectedTags)).sorted()
        selection = selected
        selectedNames = selected
    }

    // MARK: - Public Methods

    /// Starts following the tag list; calling it again does nothing.
    func start() {
        guard tagsCancellable == nil else { return }
        tagsCancellable = deps.observeTagsUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] usage in
                self?.update(with: usage.map(\.name))
            }
    }

    func isSelected(_ tag: String) -> Bool {
        selection.contains(tag)
    }

    func toggle(_ tag: String) {
        if isSelected(tag) {
            selection.removeAll { $0 == tag }
        } else {
            selection = (selection + [tag]).sorted()
        }
    }

    /// The "Add “x”" row: creates the searched tag, selects it and clears the search. Returns whether
    /// it did, so the screen can end the search.
    @discardableResult
    func addFromSearch() async -> Bool {
        guard let name = addRowName else { return false }
        do {
            try await deps.createTagUseCase.execute(name: name)
        } catch {
            Logger.shared.error("[TagsPicker] Failed to create a tag: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .tag, operation: .create)
            errorMessage = Strings.Tags.addError
            return false
        }
        if !selectedNames.contains(name) {
            selectedNames.append(name)
        }
        if !isSelected(name) {
            toggle(name)
        }
        searchText = ""
        return true
    }

    /// Return in the search field: selects an exact match, or adds the tag. Returns whether it did.
    @discardableResult
    func submitSearch() async -> Bool {
        guard let name = TagName.normalized(searchText) else { return false }
        guard candidates.contains(name) else {
            return await addFromSearch()
        }
        if !isSelected(name) {
            toggle(name)
        }
        searchText = ""
        return true
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var tagsCancellable: AnyCancellable?
    @Published private var allTags: [String] = []
    /// Tags selected when the picker opened, plus tags created in it.
    @Published private var selectedNames: [String]
    /// Recent tags as they were when the list first arrived.
    private var recentNames: [String] = []

    /// Selected tags first kept even if no transaction has them yet, then every listed tag.
    private var candidates: [String] {
        (allTags + selectedNames.filter { !allTags.contains($0) }).sorted()
    }

    // MARK: - Constants

    private enum Constants {
        static let recentLimit = 5
    }
}

// MARK: - Private Methods

private extension TagsPickerViewModel {
    func update(with tags: [String]) {
        if !hasLoaded {
            let existing = Set(tags)
            recentNames = Array(
                deps.getRecentTagsUseCase.execute()
                    .filter { existing.contains($0) && !selectedNames.contains($0) }
                    .prefix(Constants.recentLimit)
            )
        }
        allTags = tags
        hasLoaded = true
    }
}
