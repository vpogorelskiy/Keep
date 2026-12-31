#if os(Android)
import Assets
import CoreUI
import SwiftUI

/// The categories as cards, with search on top; the iOS list's counterpart with the same parameters.
///
/// A tap selects, a swipe to the left deletes, and the chevron collapses a category's subcategories. While
/// `isEditing`, all rows are one card and a long press drags them: a category takes its subcategories along.
struct CategoriesListView: View {
    // MARK: - Public Variables

    let sections: [CategorySectionViewModel]
    let isEditing: Bool
    let searchText: String
    let onSearchChanged: (String) -> Void
    let allowsDeletion: Bool
    let collapsedIds: Set<String>
    let onToggleCollapsed: (String) -> Void
    let onSelect: (String) -> Void
    let onDelete: (String) -> Void
    /// Reorder whole root sections (indices into `sections`).
    let onMoveSection: (Int, Int) -> Void
    /// Reorder children within one section (indices into that section's `children`).
    let onMoveChild: (String, Int, Int) -> Void
    let identifiers: CategoriesListIdentifiers

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            if !isEditing {
                searchField
            }
            if isEditing {
                reorderList
            } else if sections.isEmpty {
                Text(Strings.Categories.noSearchResults)
                    .foregroundStyle(AppColors.Text.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list
            }
        }
    }

    private var searchField: some View {
        InlineSearchField(
            text: Binding(get: { searchText }, set: onSearchChanged),
            placeholder: Strings.Categories.search,
            clearLabel: Strings.Common.clear,
            fieldAccessibilityIdentifier: UITestIdentifiers.Categories.searchField
        )
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
    }

    private var list: some View {
        List {
            ForEach(CategoryCard.cards(of: sections)) { card in
                Section {
                    ForEach(card.sections.flatMap(visibleRows)) { row in
                        categoryRow(row)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(identifiers.list)
    }

    /// One `ForEach`, because SkipUI moves rows only within the one they belong to.
    private var reorderList: some View {
        List {
            Section {
                ForEach(sections.flatMap(\.rows)) { row in
                    reorderRow(row)
                }
                .onMove(perform: move)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(identifiers.list)
    }
}

// MARK: - Private Methods

private extension CategoriesListView {
    func visibleRows(of section: CategorySectionViewModel) -> [CategoryRowViewModel] {
        collapsedIds.contains(section.id) ? [section.root] : section.rows
    }

    func categoryRow(_ row: CategoryRowViewModel) -> some View {
        CategoryRow(
            viewModel: row,
            subcategoryCount: sections.first { $0.id == row.id }?.children.count ?? 0,
            isCollapsed: collapsedIds.contains(row.id),
            showsCollapse: searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ) {
            onToggleCollapsed(row.id)
        }
        .padding(.horizontal, Spacing.sm)
        .listRowInsets(EdgeInsets())
        .listRowBackground(AppColors.Background.surfaceRaised)
        .onTapGesture { onSelect(row.id) }
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifiers.row(row.name))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if allowsDeletion {
                Button(role: .destructive) {
                    onDelete(row.id)
                } label: {
                    Image(icon: Icons.Categories.delete)
                }
                .destructiveSwipeTint()
                .accessibilityLabel(Strings.Common.delete)
            }
        }
    }

    func reorderRow(_ row: CategoryRowViewModel) -> some View {
        HStack(spacing: Spacing.sm) {
            CategoryRow(viewModel: row)
            Image(icon: Icons.Categories.reorderGrip)
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.sm)
        .listRowInsets(EdgeInsets())
        .listRowBackground(AppColors.Background.surfaceRaised)
        .accessibilityIdentifier(identifiers.row(row.name))
    }

    func move(from offsets: IndexSet, to destination: Int) {
        guard let source = offsets.first else { return }
        switch CategoryRowMove(sections: sections, source: source, destination: destination) {
        case let .section(from, to): onMoveSection(from, to)
        case let .child(sectionId, from, to): onMoveChild(sectionId, from, to)
        case nil: break
        }
    }
}
#endif
