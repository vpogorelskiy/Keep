import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import SwiftUI

public enum CategoriesScreenMode {
    /// Managing: Add, Reorder, swipe to delete, tap to edit.
    case manage
    /// Picking a category (transaction, favorite, deletion destination): tap selects, no Add, Reorder or Delete.
    case select
}

/// The categories list, for managing them or for picking one.
///
/// On iOS a UIKit collection view owns all row and section dragging. On Android the list only selects for now.
public struct CategoriesScreen: View {
    // MARK: - Constructors

    public init(
        viewModel: CategoriesViewModel,
        mode: CategoriesScreenMode = .manage
    ) {
        self.init(
            viewModel: viewModel,
            mode: mode,
            title: Strings.Categories.title,
            analyticsScreen: .categoriesList,
            identifiers: .standard
        )
    }

    /// For a list embedded in this module's own flows (the deletion destination picker).
    ///
    /// `viewModel` is lazy: this view is rebuilt on every parent update, the model only once.
    init(
        viewModel: @autoclosure @escaping () -> CategoriesViewModel,
        mode: CategoriesScreenMode,
        title: String,
        analyticsScreen: AnalyticsScreen,
        identifiers: CategoriesListIdentifiers
    ) {
        // Owned, not observed: the router rebuilds this view whenever Settings re-renders, and a
        // fresh view model would reset the Expense / Income selection and the reorder mode.
        _viewModel = State(wrappedValue: viewModel())
        self.mode = mode
        self.title = title
        self.analyticsScreen = analyticsScreen
        self.identifiers = identifiers
    }

    // MARK: - UI Structure

    public var body: some View {
        VStack(spacing: 0) {
            if isManaging {
                categoryTypePicker
            }
            categoriesContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheetBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarWithoutSystemGlass {
            if isManaging {
                ToolbarItem(placement: .navigationBarTrailing) {
                    toolbarActions
                }
            }
        }
        .sheet(
            item: $deletionTarget,
            onDismiss: { analytics.track(.sheetDismissed(screen: .deleteCategory)) },
            content: { category in
                CategoryDeletionSheet(categoryId: category.id)
            }
        )
        .toast($deletionFeedback.toast)
        .task { await viewModel.start() }
        .trackScreen(analyticsScreen)
    }

    @ViewBuilder private var toolbarActions: some View {
        if viewModel.isReordering {
            ConfirmButton(accessibilityLabel: Strings.Common.done) {
                viewModel.isReordering = false
            }
            .accessibilityIdentifier(UITestIdentifiers.Categories.doneButton)
        } else {
            ToolbarButtonGroup([
                .init(
                    icon: Icons.DesignSystem.add,
                    accessibilityLabel: Strings.Common.addCategory,
                    accessibilityIdentifier: UITestIdentifiers.Categories.addButton
                ) {
                    actionHandler.handle(CategoriesActions.addCategory(type: viewModel.selectedType))
                },
                .init(
                    icon: Icons.Categories.reorder,
                    accessibilityLabel: Strings.Categories.reorder,
                    accessibilityIdentifier: UITestIdentifiers.Categories.reorderButton
                ) {
                    viewModel.isReordering = true
                }
            ])
        }
    }

    private var categoryTypePicker: some View {
        CapsuleSegmentedControl(
            selection: $viewModel.selectedType,
            segments: [
                .init(.expense, title: Strings.Categories.typeExpense),
                .init(.income, title: Strings.Categories.typeIncome)
            ]
        )
        .accessibilityIdentifier(UITestIdentifiers.Categories.typePicker)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
    }

    @ViewBuilder private var categoriesContent: some View {
        switch viewModel.state {
        case .idle, .loading:
            LoadingView(message: Strings.Categories.loading)
        case .error(let message):
            ErrorView(message: message) {
                viewModel.loadCategories()
            }
        case .loaded(let sections):
            if sections.isEmpty && viewModel.searchText.isEmpty {
                emptyState
            } else {
                categoriesList(sections)
            }
        }
    }

    @ViewBuilder private var emptyState: some View {
        if isManaging {
            EmptyStateView(
                title: Strings.Categories.emptyTitle,
                message: Strings.Categories.emptyMessage,
                icon: Icons.Categories.default,
                actionTitle: Strings.Common.addCategory,
                actionAccessibilityIdentifier: UITestIdentifiers.Categories.emptyStateCTA
            ) {
                actionHandler.handle(CategoriesActions.addCategory(type: viewModel.newCategoryShortcutType))
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Categories.list)
        } else {
            Text(Strings.Categories.noSearchResults)
                .foregroundStyle(AppColors.Text.secondary)
        }
    }

    // MARK: - Private Variables

    @State private var viewModel: CategoriesViewModel
    /// One shared instance, not owned: the toast belongs to this list whatever screen deleted.
    @Bindable private var deletionFeedback = Container.shared.categoryDeletionFeedback()
    @State private var deletionTarget: SpendingCategory?
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService
    private let mode: CategoriesScreenMode
    private let title: String
    private let analyticsScreen: AnalyticsScreen
    private let identifiers: CategoriesListIdentifiers

    private var isManaging: Bool {
        mode == .manage
    }
}

// MARK: - Private Methods

private extension CategoriesScreen {
    @ViewBuilder
    func categoriesList(_ sections: [CategorySectionViewModel]) -> some View {
        #if os(iOS)
        CategoriesListView(
            sections: sections,
            isEditing: viewModel.isReordering,
            searchText: viewModel.searchText,
            onSearchChanged: { viewModel.searchText = $0 },
            allowsDeletion: isManaging,
            collapsedIds: Set(sections.filter { viewModel.isCollapsed(id: $0.id) }.map(\.id)),
            onToggleCollapsed: { viewModel.toggleCollapsed(id: $0) },
            onSelect: { id in
                let action = isManaging
                    ? CategoriesActions.editCategory(id: id)
                    : CategoriesActions.selectCategory(id: id)
                actionHandler.handle(action)
            },
            onDelete: { deletionTarget = viewModel.getCategory(by: $0) },
            onMoveSection: { viewModel.moveSection(from: $0, to: $1) },
            onMoveChild: { viewModel.moveChild(sectionId: $0, from: $1, to: $2) },
            identifiers: identifiers
        )
        #else
        // TODO(KEEP-146): reorder and delete on Android.
        CategoriesListView(
            sections: sections,
            searchText: $viewModel.searchText,
            collapsedIds: Set(sections.filter { viewModel.isCollapsed(id: $0.id) }.map(\.id)),
            onToggleCollapsed: { viewModel.toggleCollapsed(id: $0) },
            onSelect: { id in
                let action = isManaging
                    ? CategoriesActions.editCategory(id: id)
                    : CategoriesActions.selectCategory(id: id)
                actionHandler.handle(action)
            },
            identifiers: identifiers
        )
        #endif
    }
}

#if !os(Android)
#Preview {
    let mockRepository = MockCategoryRepository()
    let mockViewModel = CategoriesViewModel(
        observeCategoriesUseCase: ObserveCategoriesUseCaseImpl(
            repository: mockRepository
        ),
        deleteCategoryUseCase: DeleteCategoryUseCaseImpl(
            repository: mockRepository
        )
    )
    return CategoriesScreen(viewModel: mockViewModel)
}

private class MockCategoryRepository: CategoryRepository {
    func getCategories() async throws -> [SpendingCategory] {
        []
    }

    func getTopLevelCategories() async throws -> [SpendingCategory] {
        []
    }

    func getSubcategories(parentId: String) async throws -> [SpendingCategory] {
        []
    }

    func getCategory(id: String) async throws -> SpendingCategory? {
        nil
    }

    func createCategory(_ category: SpendingCategory) async throws {}
    func createCategories(_ categories: [SpendingCategory]) async throws {}
    func restoreCategories(_ categories: [SpendingCategory]) async throws {}
    func updateCategory(_ category: SpendingCategory) async throws {}
    func deleteCategory(id: String) async throws {}

    func categoriesUpdates() -> AsyncStream<[SpendingCategory]> {
        AsyncStream { continuation in
            continuation.yield([])
            continuation.finish()
        }
    }
}
#endif
