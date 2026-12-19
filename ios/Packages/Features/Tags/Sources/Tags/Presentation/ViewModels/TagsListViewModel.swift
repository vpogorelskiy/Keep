import Analytics
import Assets
import Combine
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import TagsApi

@MainActor
protocol TagsListViewModelDeps {
    var observeTagsUseCase: ObserveTagsUseCase { get }
    var createTagUseCase: CreateTagUseCase { get }
    var renameTagUseCase: RenameTagUseCase { get }
    var deleteTagUseCase: DeleteTagUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// What the New Tag or Rename Tag alert is editing. A new value presents the alert again.
struct TagNameEditor: Identifiable, Equatable {
    enum Purpose: Equatable {
        case create
        case rename(TagUsage)
    }

    let id = UUID()
    let purpose: Purpose
    /// The entered name that another tag already has: the alert came back to ask for another one.
    let takenName: String?
}

extension TagUsage {
    /// Some transaction has the tag. An unused tag (0) exists only on this device.
    var isUsed: Bool {
        count >= 1
    }
}

/// A tag some transactions use, waiting for the user to confirm its deletion.
struct TagDeletion: Identifiable, Equatable {
    let tag: TagUsage

    var id: String { tag.name }
}

/// Settings › Tags (Penpot "Tags").
///
/// The tags with their counts, live; search with an "Add “x”" row; New Tag and Rename Tag alerts that refuse
/// a name another tag has (tags are never merged); delete with a confirmation sheet for a used tag, or at
/// once with Undo for an unused one.
@MainActor
final class TagsListViewModel: ObservableObject {
    typealias Deps = TagsListViewModelDeps

    // MARK: - Public Variables

    @Published private(set) var tags: [TagUsage] = []
    @Published private(set) var hasLoaded = false
    @Published var searchText = ""
    @Published var editor: TagNameEditor?
    @Published var editorText = ""
    @Published var pendingDeletion: TagDeletion?
    @Published var errorMessage: String?
    @Published var toast: Toast?

    /// The tags matching the search, in list order.
    var rows: [TagUsage] {
        guard let query = TagName.normalized(searchText) else { return tags }
        return tags.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    /// The search as it would be saved, when no tag has exactly that name.
    var addRowName: String? {
        guard let name = TagName.normalized(searchText), !exists(name) else { return nil }
        return name
    }

    /// No tags at all (not just none matching the search).
    var isEmpty: Bool {
        hasLoaded && tags.isEmpty
    }

    var canSubmitName: Bool {
        TagName.normalized(editorText) != nil
    }

    // MARK: - Constructors

    /// - Parameter alertTransition: how long the closing alert takes to go before the same alert comes
    ///   back to ask for another name (tests pass zero).
    init(
        deps: Deps,
        alertTransition: Duration = .milliseconds(450)
    ) {
        self.deps = deps
        self.alertTransition = alertTransition
    }

    // MARK: - Public Methods

    /// Starts following the tag list; calling it again does nothing.
    func start() {
        guard tagsCancellable == nil else { return }
        tagsCancellable = deps.observeTagsUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] tags in
                self?.tags = tags
                self?.hasLoaded = true
            }
    }

    func startCreating() {
        editorText = ""
        editor = TagNameEditor(purpose: .create, takenName: nil)
    }

    func startRenaming(_ tag: TagUsage) {
        editorText = tag.name
        editor = TagNameEditor(purpose: .rename(tag), takenName: nil)
    }

    /// The alert's message: why it came back, or how many transactions a renamed tag has.
    func message(for editor: TagNameEditor) -> String? {
        if let takenName = editor.takenName {
            return Strings.Tags.nameExists(takenName)
        }
        if case .rename(let tag) = editor.purpose, tag.isUsed {
            return Strings.Tags.usedBy(tag.count)
        }
        return nil
    }

    /// Add or Save on the alert (already closing). A name another tag has brings the alert back.
    func submitName(for editor: TagNameEditor) async {
        guard let name = TagName.normalized(editorText) else {
            // The button is disabled for an empty name; nothing to save.
            Logger.shared.info("[TagsList] Ignoring an empty tag name")
            return
        }
        switch editor.purpose {
        case .create:
            guard !exists(name) else { return await askForAnotherName(editor.purpose, taken: name) }
            await create(name)
        case .rename(let tag):
            guard name != tag.name else { return }
            guard !exists(name) else { return await askForAnotherName(editor.purpose, taken: name) }
            await rename(tag, to: name)
        }
    }

    /// The "Add “x”" row: creates the searched tag and clears the search. Returns whether it did, so the
    /// screen can end the search.
    @discardableResult
    func addFromSearch() async -> Bool {
        guard let name = addRowName else { return false }
        guard await create(name) else { return false }
        searchText = ""
        return true
    }

    /// A used tag waits for the confirmation sheet; an unused one goes at once, with Undo.
    func requestDelete(_ tag: TagUsage) async {
        guard !tag.isUsed else {
            pendingDeletion = TagDeletion(tag: tag)
            return
        }
        if await delete(tag.name) {
            toast = undoToast(for: tag.name)
        }
    }

    /// Delete Tag on the confirmation sheet: closes it; the deletion runs once it's gone
    /// (`runConfirmedDeletion`), so an error alert can show.
    func confirmDeletion() {
        confirmedDeletion = pendingDeletion
        pendingDeletion = nil
    }

    /// Called when the confirmation sheet has closed: deletes the tag if the user confirmed.
    func runConfirmedDeletion() async {
        guard let deletion = confirmedDeletion else { return }
        confirmedDeletion = nil
        await delete(deletion.tag.name)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let alertTransition: Duration
    private var tagsCancellable: AnyCancellable?
    private var confirmedDeletion: TagDeletion?

    // MARK: - Constants

    private enum Constants {
        static let undoDuration: TimeInterval = 6
    }
}

// MARK: - Private Methods

private extension TagsListViewModel {
    func exists(_ name: String) -> Bool {
        tags.contains { $0.name == name }
    }

    /// Shows `message` in an alert, once a closing alert or sheet has gone (see `askForAnotherName`).
    func showError(_ message: String) async {
        do {
            try await Task.sleep(for: alertTransition)
        } catch {
            Logger.shared.info("[TagsList] Not showing an error: cancelled")
            return
        }
        errorMessage = message
    }

    /// Brings the alert back with the entered name. It waits for the closing alert to go: SwiftUI drops
    /// an alert presented while another is still animating away.
    func askForAnotherName(
        _ purpose: TagNameEditor.Purpose,
        taken name: String
    ) async {
        do {
            try await Task.sleep(for: alertTransition)
        } catch {
            // Cancelled: the screen is gone, nothing to ask.
            Logger.shared.info("[TagsList] Not asking for another tag name: cancelled")
            return
        }
        editor = TagNameEditor(purpose: purpose, takenName: name)
    }

    @discardableResult
    func create(_ name: String) async -> Bool {
        do {
            try await deps.createTagUseCase.execute(name: name)
            return true
        } catch {
            Logger.shared.error("[TagsList] Failed to create a tag: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .tag, operation: .create)
            await showError(Strings.Tags.addError)
            return false
        }
    }

    func rename(
        _ tag: TagUsage,
        to name: String
    ) async {
        do {
            try await deps.renameTagUseCase.execute(tag: tag.name, to: name)
        } catch TagNameError.alreadyExists {
            // A tag with that name arrived (sync) after the list was checked: ask again, no error.
            Logger.shared.info("[TagsList] Rename refused: the name already exists")
            await askForAnotherName(.rename(tag), taken: name)
        } catch {
            Logger.shared.error("[TagsList] Failed to rename a tag: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .tag, operation: .write)
            await showError(Strings.Tags.renameError(tag.name))
        }
    }

    @discardableResult
    func delete(_ name: String) async -> Bool {
        do {
            try await deps.deleteTagUseCase.execute(tag: name)
            return true
        } catch {
            Logger.shared.error("[TagsList] Failed to delete a tag: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .tag, operation: .delete)
            await showError(Strings.Tags.deleteError(name))
            return false
        }
    }

    func undoToast(
        for name: String,
        message: String? = nil
    ) -> Toast {
        Toast(
            message: message ?? Strings.Tags.deleted(name),
            systemImage: message == nil ? Icons.Tags.delete : nil,
            actionTitle: Strings.Tags.undo,
            actionAccessibilityIdentifier: UITestIdentifiers.Tags.undoButton,
            duration: Constants.undoDuration
        ) { [weak self] in
            Task { await self?.undo(name) }
        }
    }

    /// Brings an unused tag back. A failed Undo offers Undo again.
    func undo(_ name: String) async {
        do {
            try await deps.createTagUseCase.execute(name: name)
        } catch {
            Logger.shared.error("[TagsList] Failed to restore a deleted tag: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .tag, operation: .create)
            toast = undoToast(for: name, message: Strings.Tags.restoreError(name))
        }
    }
}
