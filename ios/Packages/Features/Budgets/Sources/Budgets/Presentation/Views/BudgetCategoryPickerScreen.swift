import Analytics
import Assets
import CoreUI
import SwiftUI

/// Pushed from the plan editor (Penpot "Add Categories / …"): pick categories, then Add.
struct BudgetCategoryPickerScreen: View {
    // MARK: - Constructors

    init(
        viewModel: BudgetCategoryPickerViewModel,
        onDone: @escaping ([String]) -> Void
    ) {
        _viewModel = StateObject(wrappedValue: viewModel)
        self.onDone = onDone
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if viewModel.isLoaded && viewModel.categories.isEmpty {
                    Text(Strings.BudgetEditor.pickerEmpty)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.secondary)
                        .padding(Spacing.md)
                } else {
                    SectionHeader(
                        Strings.BudgetEditor.pickerSection,
                        trailing: viewModel.selectedIds.isEmpty ? nil : Strings.BudgetEditor.selectedCount(viewModel.selectedIds.count)
                    )
                    list
                    Text(Strings.BudgetEditor.pickerFooter)
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                        .padding(.horizontal, Spacing.md)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.xl)
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.BudgetEditor.pickerTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ConfirmButton(accessibilityLabel: Strings.Common.add, isEnabled: !viewModel.selectedIds.isEmpty) {
                    onDone(viewModel.selectedIds)
                }
                .accessibilityIdentifier(UITestIdentifiers.BudgetCategoryPicker.addButton)
            }
        }
        .task {
            await viewModel.load()
        }
        .trackScreen(.budgetCategoryPicker)
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(viewModel.categories) { category in
                let isSelected = viewModel.selectedIds.contains(category.id)
                Button {
                    viewModel.toggle(category.id)
                } label: {
                    HStack(spacing: Spacing.sm) {
                        CategoryIconView(iconId: category.icon ?? Icons.Categories.default, on: .raised)
                        Text(category.name)
                            .font(AppFonts.body)
                            .foregroundStyle(AppColors.Text.primary)
                        Spacer(minLength: Spacing.xs)
                        Image(systemName: isSelected ? Icons.Budgets.selected : Icons.Budgets.unselected)
                            .font(AppFonts.title3)
                            .foregroundStyle(isSelected ? AppColors.accent : AppColors.Text.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Spacing.md)
                    .frame(minHeight: Size.row)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier(UITestIdentifiers.BudgetCategoryPicker.row(category.id))
            }
        }
        .cardBackground(.raised)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.BudgetCategoryPicker.list)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: BudgetCategoryPickerViewModel

    private let onDone: ([String]) -> Void
}
