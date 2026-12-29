#if os(Android)
import Assets
import CoreUI
import SwiftUI

/// The categories as cards, with search on top; a tap selects one and the chevron collapses its subcategories.
struct CategoriesListView: View {
    // MARK: - Public Variables

    let sections: [CategorySectionViewModel]
    @Binding var searchText: String
    let collapsedIds: Set<String>
    let onToggleCollapsed: (String) -> Void
    let onSelect: (String) -> Void
    let identifiers: CategoriesListIdentifiers

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            InlineSearchField(
                text: $searchText,
                placeholder: Strings.Categories.search,
                clearLabel: Strings.Common.clear,
                fieldAccessibilityIdentifier: UITestIdentifiers.Categories.searchField
            )
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xs)
            if sections.isEmpty {
                Text(Strings.Categories.noSearchResults)
                    .foregroundStyle(AppColors.Text.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list
            }
        }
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
            showsCollapse: searchText.isEmpty
        ) {
            onToggleCollapsed(row.id)
        }
        .padding(.horizontal, Spacing.sm)
        .listRowInsets(EdgeInsets())
        .listRowBackground(AppColors.Background.surfaceRaised)
        .onTapGesture { onSelect(row.id) }
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(identifiers.row(row.name))
    }
}
#endif
