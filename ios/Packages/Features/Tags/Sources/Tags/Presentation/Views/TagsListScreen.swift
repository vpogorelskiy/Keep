import Analytics
import Assets
import CoreDomain
import CoreUI
import SwiftUI

/// Settings › Manage › Tags (Penpot "Tags"). Pushed inside the Settings sheet: no stack or
/// close button of its own. Each row shows the tag's transaction count or "Unused"; tapping a row
/// renames it, swipe offers Delete, the context menu Rename and Delete, `+` adds a tag.
struct TagsListScreen: View {
    // MARK: - Constructors

    /// The router rebuilds this view whenever Settings re-renders; only the first `viewModel` is kept.
    init(viewModel: @autoclosure @escaping () -> TagsListViewModel) {
        _viewModel = State(wrappedValue: viewModel())
    }

    // MARK: - UI Structure

    var body: some View {
        content
            .background(AppColors.Background.sheet)
            .navigationTitle(Strings.Tags.title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $viewModel.searchText,
                isPresented: $isSearchPresented,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Strings.Tags.searchPlaceholder
            )
            .onSubmit(of: .search) {
                Task { await endSearch(after: viewModel.addFromSearch()) }
            }
            .toolbarWithoutSystemGlass {
                ToolbarItem(placement: .navigationBarTrailing) {
                    GlassIconButton(systemName: Icons.DesignSystem.add, accessibilityLabel: Strings.Tags.newTagTitle) {
                        viewModel.startCreating()
                    }
                    .accessibilityIdentifier(UITestIdentifiers.Tags.addButton)
                }
            }
            .alert(
                editorTitle,
                isPresented: editorBinding,
                presenting: viewModel.editor
            ) { editor in
                TextField(Strings.Tags.namePlaceholder, text: $viewModel.editorText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier(UITestIdentifiers.Tags.nameField)
                Button(Strings.Common.cancel, role: .cancel) {}
                Button(isCreating(editor) ? Strings.Common.add : Strings.Common.save) {
                    let alertId = isCreating(editor) ? Constants.newTagAlertId : Constants.renameTagAlertId
                    analytics.track(.alertActionTapped(alertId: alertId, action: .confirm))
                    Task { await viewModel.submitName(for: editor) }
                }
                .disabled(!viewModel.canSubmitName)
            } message: { editor in
                if let message = viewModel.message(for: editor) {
                    Text(message)
                }
            }
            .alert(
                viewModel.errorMessage ?? "",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.errorMessage = nil } }
                )
            ) {
                Button(Strings.Common.ok, role: .cancel) {}
            }
            .sheet(
                item: $viewModel.pendingDeletion,
                onDismiss: {
                    analytics.track(.sheetDismissed(screen: .deleteTag))
                    Task { await viewModel.runConfirmedDeletion() }
                },
                content: deleteSheet
            )
            .toast($viewModel.toast)
            .task {
                await viewModel.observeTags()
            }
            .trackScreen(.tagsList)
    }

    @ViewBuilder private var content: some View {
        if !viewModel.hasLoaded {
            Color.clear
        } else if viewModel.isEmpty, viewModel.searchText.isEmpty {
            ContentUnavailableView {
                Label(Strings.Tags.emptyTitle, systemImage: Icons.Tags.empty)
            } description: {
                Text(Strings.Tags.emptyMessage)
            } actions: {
                Button(Strings.Tags.addTag) {
                    viewModel.startCreating()
                }
                .font(AppFonts.headline)
                .accessibilityIdentifier(UITestIdentifiers.Tags.emptyStateCTA)
            }
            .tint(AppColors.accent)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Tags.emptyState)
        } else {
            list
        }
    }

    private var list: some View {
        List {
            if let name = viewModel.addRowName {
                Section {
                    TagAddRow(name: name) {
                        Task { await endSearch(after: viewModel.addFromSearch()) }
                    }
                } footer: {
                    if viewModel.rows.isEmpty {
                        footnote(Strings.Tags.noMatch(name))
                    }
                }
            }
            if !viewModel.rows.isEmpty {
                Section {
                    ForEach(viewModel.rows, id: \.name) { row($0) }
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Spacing.betweenSections)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(UITestIdentifiers.Tags.list)
    }

    /// Closing clears only the alert that was shown, not one asking again that replaced it meanwhile.
    private var editorBinding: Binding<Bool> {
        let shownId = viewModel.editor?.id
        return Binding(
            get: { viewModel.editor != nil },
            set: { isPresented in
                if !isPresented, viewModel.editor?.id == shownId {
                    viewModel.editor = nil
                }
            }
        )
    }

    private var editorTitle: String {
        guard let editor = viewModel.editor else { return "" }
        return isCreating(editor) ? Strings.Tags.newTagTitle : Strings.Tags.renameTitle
    }

    // MARK: - Private Variables

    @State private var viewModel: TagsListViewModel
    @State private var isSearchPresented = false
    @Environment(\.analyticsService)
    private var analytics

    // MARK: - Constants

    private enum Constants {
        static let newTagAlertId = "new_tag"
        static let renameTagAlertId = "rename_tag"
        static let deleteTagAlertId = "delete_tag"
    }
}

// MARK: - Private Methods

private extension TagsListScreen {
    /// Ends the search once a tag was added or picked from it, so the list (and the toolbar, which an
    /// active search hides) shows again.
    func endSearch(after didFinish: Bool) {
        if didFinish {
            isSearchPresented = false
        }
    }

    func isCreating(_ editor: TagNameEditor) -> Bool {
        editor.purpose == .create
    }

    func row(_ tag: TagUsage) -> some View {
        Button {
            analytics.track(.rowTapped(entityType: .tag))
            viewModel.startRenaming(tag)
        } label: {
            TagRowLabel(name: tag.name, value: tag.isUsed ? String(tag.count) : Strings.Tags.unused)
        }
        .buttonStyle(.plain)
        .listRowBackground(AppColors.Background.surfaceRaised)
        .accessibilityLabel(tag.name)
        .accessibilityValue(tag.isUsed ? Strings.Tags.usedBy(tag.count) : Strings.Tags.unused)
        .accessibilityIdentifier(UITestIdentifiers.Tags.row(tag.name))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            // Only Delete: Rename is a tap on the row (and in the context menu).
            deleteButton(tag)
        }
        .contextMenu {
            renameButton(tag)
            deleteButton(tag)
        }
    }

    func renameButton(_ tag: TagUsage) -> some View {
        Button {
            viewModel.startRenaming(tag)
        } label: {
            Label(Strings.Tags.renameAction, systemImage: Icons.Tags.rename)
        }
        .tint(AppColors.Text.secondary)
    }

    /// Not `role: .destructive`: in swipe actions that removes the row at once, before a used tag's
    /// confirmation.
    func deleteButton(_ tag: TagUsage) -> some View {
        Button {
            Task { await viewModel.requestDelete(tag) }
        } label: {
            Label(Strings.Common.delete, systemImage: Icons.Tags.delete)
        }
        .tint(AppColors.Money.negative)
    }

    func deleteSheet(_ deletion: TagDeletion) -> some View {
        ConfirmationSheet(
            heroSystemImage: Icons.Tags.delete,
            tone: .destructive,
            title: Strings.Tags.deleteConfirmTitle(deletion.tag.name),
            message: Strings.Tags.deleteConfirmMessage(deletion.tag.count),
            closeLabel: Strings.Common.close,
            closeAccessibilityIdentifier: UITestIdentifiers.Tags.deleteCloseButton,
            primary: ConfirmationAction(
                Strings.Tags.deleteConfirmAction,
                role: .destructive,
                accessibilityIdentifier: UITestIdentifiers.Tags.deleteConfirmButton
            ) {
                analytics.track(.alertActionTapped(alertId: Constants.deleteTagAlertId, action: .delete))
                viewModel.confirmDeletion()
            },
            fitsContent: true,
            onClose: { viewModel.pendingDeletion = nil },
            content: { EmptyView() }
        )
        .trackScreen(.deleteTag)
    }

    func footnote(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
    }
}
