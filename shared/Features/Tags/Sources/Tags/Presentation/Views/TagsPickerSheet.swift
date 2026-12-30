import Analytics
import Assets
import CoreUI
import SwiftUI

/// The tag picker over Add Transaction, Add Favorite and the recurring rule form (Penpot "Tags" › Tag Picker).
///
/// ✕, "Tags", ✓, search, and Selected / Recent / All Tags. Opens at the medium detent so the form stays
/// visible. ✕ or a swipe down keeps the form's tags; ✓ hands the selection back.
struct TagsPickerSheet: View {
    // MARK: - Constructors

    init(
        selectedTags: Binding<[String]>,
        viewModel: @autoclosure @escaping () -> TagsPickerViewModel
    ) {
        _selectedTags = selectedTags
        _viewModel = State(wrappedValue: viewModel())
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            content
                .sheetBackground()
                .navigationTitle(Strings.Tags.title)
                .navigationBarTitleDisplayMode(.inline)
                .pinnedSearchField(
                    text: $viewModel.searchText,
                    isPresented: $isSearchPresented,
                    prompt: Strings.Tags.searchPlaceholder
                )
                .onSubmit(of: .search) {
                    Task { await endSearch(after: viewModel.submitSearch()) }
                }
                .toolbarWithoutSystemGlass {
                    ToolbarItem(placement: .cancellationAction) {
                        GlassIconButton(icon: Icons.DesignSystem.close, accessibilityLabel: Strings.Common.close) {
                            analytics.track(.closeTapped(screen: .tagsPicker))
                            dismiss()
                        }
                        .accessibilityIdentifier(UITestIdentifiers.Tags.closeButton)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        ConfirmButton(accessibilityLabel: Strings.Common.done) {
                            selectedTags = viewModel.selection
                            dismiss()
                        }
                        .accessibilityIdentifier(UITestIdentifiers.Tags.confirmButton)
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
        }
        // At medium height Android's keyboard would cover the results: a sheet can't grow there.
        .sheetDetents([.medium, .large], androidDetent: .large)
        .task {
            await viewModel.observeTags()
        }
        .trackScreen(.tagsPicker)
    }

    @ViewBuilder private var content: some View {
        if viewModel.isEmpty, !viewModel.isSearching {
            // No tags yet: typing a name in the search field offers to add it.
            ContentUnavailableView {
                Label(Strings.Tags.emptyTitle, icon: Icons.Tags.empty)
            } description: {
                Text(Strings.Tags.emptyMessage)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Tags.emptyState)
        } else {
            list
        }
    }

    private var list: some View {
        List {
            if viewModel.isSearching {
                searchSections
            } else {
                section(Strings.Tags.sectionSelected, tags: viewModel.selectedSection)
                section(Strings.Tags.sectionRecent, tags: viewModel.recentSection)
                section(Strings.Tags.sectionAll, tags: viewModel.allSection)
            }
        }
        .listStyle(.insetGrouped)
        .sectionSpacing(Spacing.betweenSections)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(UITestIdentifiers.Tags.pickerList)
    }

    @ViewBuilder private var searchSections: some View {
        if let name = viewModel.addRowName {
            Section {
                TagAddRow(name: name) {
                    Task { await endSearch(after: viewModel.addFromSearch()) }
                }
            } footer: {
                if viewModel.searchResults.isEmpty {
                    Text(Strings.Tags.noMatch(name))
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                }
            }
        }
        if !viewModel.searchResults.isEmpty {
            Section {
                ForEach(viewModel.searchResults, id: \.self) { row($0) }
            }
        }
    }

    // MARK: - Private Variables

    @Binding private var selectedTags: [String]
    @State private var viewModel: TagsPickerViewModel
    @State private var isSearchPresented = false
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.analyticsService)
    private var analytics
}

// MARK: - Private Methods

private extension TagsPickerSheet {
    /// Ends the search once a tag was added or picked from it, so the list (and the toolbar, which an
    /// active search hides) shows again.
    func endSearch(after didFinish: Bool) {
        if didFinish {
            isSearchPresented = false
        }
    }

    @ViewBuilder
    func section(
        _ title: String,
        tags: [String]
    ) -> some View {
        if !tags.isEmpty {
            Section {
                ForEach(tags, id: \.self) { row($0) }
            } header: {
                Text(title)
                    .textCase(.uppercase)
                    .font(AppFonts.footnoteEmphasized)
                    .foregroundStyle(AppColors.Text.secondary)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    func row(_ tag: String) -> some View {
        let isSelected = viewModel.isSelected(tag)
        return Button {
            viewModel.toggle(tag)
        } label: {
            TagRowLabel(name: tag, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .listRowBackground(AppColors.Background.surfaceRaised)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(UITestIdentifiers.Tags.row(tag))
    }
}
