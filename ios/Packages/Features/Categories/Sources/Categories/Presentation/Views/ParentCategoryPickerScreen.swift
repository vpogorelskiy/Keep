import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import SwiftUI

/// The form's parent choices are roots of the same type; None promotes a leaf to the top level.
struct ParentCategoryPickerScreen: View {
    // MARK: - Constructors

    init(
        configuration: ParentCategoryPickerConfiguration,
        onSelect: @escaping (String?) -> Void
    ) {
        self.configuration = configuration
        self.onSelect = onSelect
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                InlineSearchField(
                    text: $query,
                    placeholder: Strings.Categories.search,
                    clearLabel: Strings.Categories.formClear
                )
                .accessibilityIdentifier(UITestIdentifiers.Categories.parentSearchField)
                noneSection
                categoriesSection
                    .padding(.top, Spacing.xs)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.sm)
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.Categories.formParentCategory)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen(.parentCategoryPicker)
    }

    private var noneSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Button {
                onSelect(nil)
            } label: {
                HStack {
                    Text(Strings.Categories.formNone)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                    Spacer()
                    if configuration.selectedId == nil {
                        checkmark
                    }
                }
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: Size.touchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .cardBackground(.raised)
            .accessibilityIdentifier(UITestIdentifiers.Categories.parentNoneRow)
            .accessibilityAddTraits(configuration.selectedId == nil ? .isSelected : [])
            Text(Strings.Categories.formParentPickerHint)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .padding(.horizontal, Spacing.md)
        }
    }

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(
                configuration.type == .expense
                    ? Strings.Categories.parentExpenseHeader
                    : Strings.Categories.parentIncomeHeader
            )
            LazyVStack(spacing: 0) {
                ForEach(filteredCategories) { category in
                    categoryRow(category)
                }
            }
            .cardBackground(.raised)
        }
    }

    private var checkmark: some View {
        Image(systemName: Icons.DesignSystem.confirm)
            .foregroundStyle(AppColors.accent)
            .accessibilityHidden(true)
    }

    // MARK: - Private Variables

    @State private var query = ""
    private let configuration: ParentCategoryPickerConfiguration
    private let onSelect: (String?) -> Void

    private var filteredCategories: [SpendingCategory] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return configuration.categories.filter {
            search.isEmpty || $0.name.localizedStandardContains(search)
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let separatorHeight: CGFloat = 0.5
        /// Separators start under the name, past the icon.
        static let separatorInset: CGFloat = 60
    }
}

// MARK: - Private Methods

private extension ParentCategoryPickerScreen {
    func categoryRow(_ category: SpendingCategory) -> some View {
        let isSelected = configuration.selectedId == category.id
        return Button {
            onSelect(category.id)
        } label: {
            HStack(spacing: Spacing.sm) {
                CategoryIconView(iconId: category.icon ?? Icons.Categories.default, on: .raised)
                Text(category.name)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                Spacer()
                if isSelected {
                    checkmark
                }
            }
            .padding(.horizontal, Spacing.sm)
            .frame(minHeight: Size.row)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if category.id != filteredCategories.last?.id {
                    AppColors.separator
                        .frame(height: Constants.separatorHeight)
                        .padding(.leading, Constants.separatorInset)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Categories.row(name: category.name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
