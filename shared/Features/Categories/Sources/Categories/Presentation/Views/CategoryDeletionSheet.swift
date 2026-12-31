import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import SwiftUI

/// Shared by swipe deletion and the Edit form, built on CoreUI's `ConfirmationSheet`. Self-contained:
/// its destination picker (the Categories list in picker mode, without the categories being deleted)
/// is pushed on its own stack, and success shows the Undo toast on the list.
struct CategoryDeletionSheet: View {
    // MARK: - Constructors

    init(
        categoryId: String,
        onDeleted: @escaping () -> Void = {}
    ) {
        _viewModel = State(wrappedValue: Container.shared.categoryDeletionViewModel(categoryId))
        self.onDeleted = onDeleted
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .sheetBackground()
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $showsDestinationPicker) {
                    destinationPicker
                        .popsWithBinding($showsDestinationPicker)
                }
        }
        .accessibilityIdentifier(UITestIdentifiers.Categories.deleteConfirmation)
        .disabled(viewModel.isDeleting)
        .interactiveDismissDisabled(viewModel.isDeleting)
        .sheetDetents([.medium, .large], selection: $detent, androidDetent: .large)
        .onChange(of: showsDestinationPicker) { _, isShown in
            // The grouped list needs the room; the confirmation itself fits the medium detent.
            if isShown {
                detent = .large
            }
        }
        .task { await viewModel.load() }
        .onChange(of: viewModel.didDelete) { _, didDelete in
            guard didDelete else { return }
            dismiss()
            onDeleted()
        }
        .trackScreen(.deleteCategory)
    }

    @ViewBuilder private var content: some View {
        if let preview = viewModel.preview {
            ConfirmationSheet(
                heroSystemImage: Icons.Categories.delete,
                tone: .destructive,
                title: Strings.Categories.deleteQuestion(preview.category.name),
                message: summary(preview),
                closeLabel: Strings.Common.close,
                closeAccessibilityIdentifier: UITestIdentifiers.Categories.cancelDeleteButton,
                primary: ConfirmationAction(
                    Strings.Categories.deleteCategory,
                    role: .destructive,
                    isEnabled: viewModel.canDelete,
                    isLoading: viewModel.isDeleting,
                    accessibilityIdentifier: UITestIdentifiers.Categories.deleteButton
                ) {
                    Task { await viewModel.delete() }
                },
                onClose: close
            ) {
                choiceCard
            }
        } else if let errorMessage = viewModel.errorMessage {
            ErrorView(message: errorMessage) {
                Task { await viewModel.load() }
            }
        } else {
            ProgressView()
        }
    }

    private var choiceCard: some View {
        VStack(spacing: 0) {
            Button {
                viewModel.chooseMoveTransactions()
                showsDestinationPicker = true
            } label: {
                HStack {
                    checkmark(isSelected: viewModel.movesTransactions)
                    Text(Strings.Categories.moveTransactions)
                        .lineLimit(1)
                        .layoutPriority(1)
                    Spacer(minLength: Spacing.xxs)
                    Text(viewModel.destinationName ?? Strings.Categories.formNone)
                        .lineLimit(1)
                        .foregroundStyle(AppColors.Text.secondary)
                    Image(icon: Icons.Categories.chevronRight)
                        .foregroundStyle(AppColors.Text.tertiary)
                }
                .padding(Spacing.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Categories.moveTransactions)
            Divider()
                .padding(.leading, Constants.dividerInset)
            Button {
                viewModel.leaveUncategorized()
            } label: {
                HStack {
                    checkmark(isSelected: !viewModel.movesTransactions)
                    Text(Strings.Categories.leaveUncategorized)
                    Spacer()
                }
                .padding(Spacing.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Categories.leaveUncategorized)
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Money.negative)
                    .padding([.horizontal, .bottom], Spacing.md)
            }
        }
        .font(AppFonts.body)
        .foregroundStyle(AppColors.Text.primary)
    }

    /// The same grouped list as Categories, in picker mode: no Add, Reorder or Delete, and the
    /// category being deleted is hidden together with its subcategories.
    @ViewBuilder private var destinationPicker: some View {
        if let category = viewModel.preview?.category {
            CategoriesScreen(
                viewModel: Container.shared.filteredCategoriesViewModel(
                    CategorySelectionListConfig(
                        filteredBy: category.type,
                        newCategoryShortcutType: category.type,
                        excludedCategoryIds: [category.id]
                    )
                ),
                mode: .select,
                title: Strings.Categories.chooseCategory,
                analyticsScreen: .categoryMoveDestination,
                identifiers: .deletionDestination
            )
            .actionHandler { action in
                guard let action = action as? CategoriesActions,
                      case .selectCategory(let id) = action
                else { return }
                viewModel.selectDestination(id: id)
                showsDestinationPicker = false
            }
        }
    }

    // MARK: - Private Variables

    @State private var viewModel: CategoryDeletionViewModel
    @State private var showsDestinationPicker = false
    @State private var detent: PresentationDetent = .medium
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService
    private let onDeleted: () -> Void

    // MARK: - Constants

    private enum Constants {
        static let dividerInset: CGFloat = 54
        static let checkmarkWidth: CGFloat = 22
    }
}

// MARK: - Private Methods

private extension CategoryDeletionSheet {
    func close() {
        analytics.track(.closeTapped(screen: .deleteCategory))
        dismiss()
    }

    func summary(_ preview: CategoryDeletionPreview) -> String {
        guard preview.subcategoryCount > 0 else {
            return Strings.Categories.deletionTransactions(preview.transactionCount)
        }
        return Strings.Categories.deletionSummary(
            subcategories: preview.subcategoryCount,
            transactions: preview.transactionCount
        )
    }

    func checkmark(isSelected: Bool) -> some View {
        Image(icon: Icons.DesignSystem.confirm)
            .foregroundStyle(AppColors.accent)
            .opacity(isSelected ? 1 : 0)
            .frame(width: Constants.checkmarkWidth)
            .accessibilityHidden(true)
    }
}
