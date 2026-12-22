import Assets
import CoreDomain
import CoreUI
import Icons
import SwiftUI

/// The favorite picker opened by the star on Add Transaction (Penpot "Favorite Picker").
///
/// It offers search, "Remove name" while the transaction has one, Recent and All favorites, "Use “…”"
/// for a new name, and an empty state.
struct FavoriteSelectionSheet: View {
    // MARK: - Constructors

    init(viewModel: FavoriteSelectionSheetViewModel) {
        self.viewModel = viewModel
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    InlineSearchField(
                        text: $viewModel.query,
                        placeholder: Strings.Transactions.formSearchFavorites,
                        clearLabel: Strings.Common.clear,
                        fieldAccessibilityIdentifier: UITestIdentifiers.Transactions.favoriteSearchField,
                        focusOnAppear: true
                    ) {
                        if viewModel.addCurrentInput() {
                            dismiss()
                        }
                    }
                    if viewModel.hasName {
                        removeNameCard
                    }
                    if viewModel.isSearching {
                        searchContent
                    } else if viewModel.hasFavorites {
                        browseContent
                    } else {
                        emptyState
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AppColors.Background.sheet)
            .navigationTitle(Strings.Transactions.formSectionFavorites)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CloseButton(action: { dismiss() }, tint: AppColors.Text.primary)
                }
            }
        }
    }

    private var removeNameCard: some View {
        Button {
            viewModel.clearName()
            dismiss()
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: Icons.Transactions.favoriteRemoveName)
                    .foregroundStyle(AppColors.Text.secondary)
                    .frame(width: Size.iconContainer)
                Text(Strings.Transactions.favoritesRemoveName)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardBackground(.raised)
        .accessibilityIdentifier(UITestIdentifiers.Transactions.favoriteClearButton)
    }

    @ViewBuilder private var browseContent: some View {
        if !viewModel.recentFavorites.isEmpty {
            section(Strings.Transactions.favoritesRecent, favorites: viewModel.recentFavorites)
        }
        section(Strings.Transactions.favoritesAll, favorites: viewModel.allFavorites)
    }

    @ViewBuilder private var searchContent: some View {
        if viewModel.shouldShowAddRow {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                AddRow(Strings.Transactions.favoritesUseName(viewModel.trimmedQuery)) {
                    if viewModel.addCurrentInput() {
                        dismiss()
                    }
                }
                .cardBackground(.raised)
                .accessibilityIdentifier(UITestIdentifiers.Transactions.favoriteAddButton)
                Text(Strings.Transactions.favoritesUseNameFootnote)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
            }
        }
        if viewModel.searchResults.isEmpty {
            Text(Strings.Transactions.favoritesNoMatches(viewModel.trimmedQuery))
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.lg)
        } else {
            card(favorites: viewModel.searchResults)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: Icons.Transactions.favoritePickerEmpty)
                .scaledFont(size: Constants.emptyIconSize, relativeTo: .largeTitle)
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
            Text(Strings.Transactions.favoritesEmptyTitle)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
            Text(Strings.Transactions.favoritesEmptyMessage)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Constants.emptyTopPadding)
        .padding(.horizontal, Spacing.lg)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.Transactions.favoritePickerEmptyState)
    }

    // MARK: - Private Variables

    @ObservedObject private var viewModel: FavoriteSelectionSheetViewModel
    @Environment(\.dismiss)
    private var dismiss

    // MARK: - Constants

    private enum Constants {
        static let emptyIconSize: CGFloat = 44
        static let emptyTopPadding: CGFloat = 80
    }
}

// MARK: - Private Methods

private extension FavoriteSelectionSheet {
    func section(_ title: String, favorites: [Favorite]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(title)
            card(favorites: favorites)
        }
    }

    func card(favorites: [Favorite]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(favorites.enumerated()), id: \.element.id) { index, favorite in
                favoriteRow(favorite, showsSeparator: index < favorites.count - 1)
            }
        }
        .cardBackground(.raised)
    }

    func favoriteRow(_ favorite: Favorite, showsSeparator: Bool) -> some View {
        let row = viewModel.row(for: favorite)
        return Button {
            viewModel.applyFavorite(favorite)
            dismiss()
        } label: {
            MoneyRow(
                iconId: row.iconId,
                title: row.title,
                subtitle: row.subtitle,
                trailing: row.amount.map(MoneyRow.Trailing.amount) ?? .placeholder(Strings.Common.anyAmount),
                kind: row.kind,
                on: .raised,
                showsSeparator: showsSeparator
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(viewModel.isFavoriteSelected(favorite) ? .isSelected : [])
        .accessibilityIdentifier(UITestIdentifiers.Transactions.favoriteRow(id: favorite.id))
    }
}
