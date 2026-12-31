import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import Icons
import SwiftUI

public enum CategoryFormMode {
    case create
    case edit
}

/// The shared Add/Edit form keeps icon and name together, followed by category details.
public struct AddCategoryScreen: View {
    // MARK: - Constructors

    public init(
        viewModel: AddCategoryViewModel,
        mode: CategoryFormMode = .create
    ) {
        _viewModel = State(wrappedValue: viewModel)
        self.mode = mode
    }

    // MARK: - UI Structure

    public var body: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                nameCard
                if !isEditMode {
                    typeSection
                }
                detailsSection
                if isEditMode {
                    deleteButton
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.lg)
        }
        .sheetBackground()
        .navigationTitle(isEditMode ? Strings.Common.editCategory : Strings.Common.addCategory)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarWithoutSystemGlass {
            ToolbarItem(placement: .confirmationAction) {
                ConfirmButton(
                    accessibilityLabel: Strings.Common.save,
                    isEnabled: viewModel.isFormValid && viewModel.state != .saving
                ) {
                    viewModel.save()
                }
                .accessibilityIdentifier(UITestIdentifiers.Categories.saveButton)
            }
        }
        .alert(Strings.Common.error, isPresented: errorBinding) {
            Button(Strings.Common.close, role: .cancel) {
                analytics.track(.alertActionTapped(alertId: Constants.saveErrorAlertId, action: .cancel))
                viewModel.clearError()
            }
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(isPresented: $showsDeletion, onDismiss: handleDeletionDismissed) {
            if let id = viewModel.editingCategoryId {
                CategoryDeletionSheet(categoryId: id) {
                    didDelete = true
                }
                .sheetEdgeBackground()
            }
        }
        .onChange(of: viewModel.state) { _, state in
            if state == .saved {
                dismiss()
            }
        }
        .task { await viewModel.start() }
        .trackScreen(.addCategory)
    }

    private var nameCard: some View {
        HStack(spacing: Spacing.md) {
            Button {
                actionHandler.handle(AddCategoryActions.selectIcon)
            } label: {
                iconPreview
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Strings.Categories.formIconEdit)
            .accessibilityIdentifier(UITestIdentifiers.Categories.iconRow)
            TextField(Strings.Categories.formName, text: $viewModel.name)
                .plainTextField()
                .font(AppFonts.body)
                .textInputAutocapitalization(.sentences)
                .accessibilityIdentifier(UITestIdentifiers.Categories.nameField)
            if !viewModel.name.isEmpty {
                Button {
                    viewModel.name = ""
                } label: {
                    Image(icon: Icons.DesignSystem.clear)
                        .foregroundStyle(AppColors.Text.tertiary)
                        .frame(minWidth: Size.touchTarget, minHeight: Size.touchTarget)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Strings.Categories.formClear)
            }
        }
        .padding(.leading, Spacing.sm)
        .padding(.trailing, Spacing.xxs)
        .padding(.vertical, Spacing.sm)
        .cardBackground(.raised)
    }

    private var iconPreview: some View {
        CatalogOrSystemIcon(iconId: viewModel.selectedIcon)
            .frame(width: Constants.iconSize, height: Constants.iconSize)
            .frame(width: Constants.iconContainerSize, height: Constants.iconContainerSize)
            .background(AppColors.Background.sheet, in: Circle())
            .overlay(alignment: .bottomTrailing) {
                Image(icon: Icons.Categories.editIcon)
                    .font(AppFonts.captionEmphasized)
                    .foregroundStyle(AppColors.onAccent)
                    .frame(width: Constants.editBadgeSize, height: Constants.editBadgeSize)
                    .background(AppColors.accent, in: Circle())
                    .overlay(Circle().stroke(AppColors.Background.surfaceRaised, lineWidth: Constants.editBadgeBorder))
            }
    }

    private var typeSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(Strings.Categories.formType)
            CapsuleSegmentedControl(
                selection: $viewModel.type,
                segments: [
                    .init(.expense, title: Strings.Categories.typeExpense),
                    .init(.income, title: Strings.Categories.typeIncome)
                ]
            )
            .accessibilityIdentifier(UITestIdentifiers.Categories.typeRow)
        }
    }

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            VStack(spacing: 0) {
                if isEditMode {
                    FormRow(Strings.Categories.formType, value: typeName, accessory: .none, showsSeparator: true)
                        .accessibilityIdentifier(UITestIdentifiers.Categories.immutableTypeRow)
                }
                parentRow
            }
            .cardBackground(.raised)
            Text(isEditMode ? Strings.Categories.formTypeImmutable : Strings.Categories.formParentHint)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .padding(.horizontal, Spacing.md)
        }
    }

    private var parentRow: some View {
        Button {
            actionHandler.handle(AddCategoryActions.selectParent)
        } label: {
            FormRow(
                Strings.Categories.formParentLabel,
                value: viewModel.selectedParentCategory?.name ?? Strings.Categories.formNone,
                accessory: viewModel.canChooseParent ? .chevron : .none
            )
        }
        .buttonStyle(.plain)
        .disabled(!viewModel.canChooseParent)
        .accessibilityIdentifier(UITestIdentifiers.Categories.parentRow)
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            didDelete = false
            showsDeletion = true
        } label: {
            Text(Strings.Categories.deleteCategory)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Money.negative)
                .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                .cardBackground(.raised)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Categories.formDeleteButton)
    }

    // MARK: - Private Variables

    @State private var viewModel: AddCategoryViewModel
    @State private var showsDeletion = false
    @State private var didDelete = false
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService
    private let mode: CategoryFormMode

    private var isEditMode: Bool {
        if case .edit = mode {
            return true
        }
        return false
    }

    private var typeName: String {
        viewModel.type == .expense ? Strings.Categories.typeExpense : Strings.Categories.typeIncome
    }

    private var errorMessage: String? {
        if case .error(let message) = viewModel.state {
            return message
        }
        return nil
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.clearError()
                }
            }
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let iconSize: CGFloat = 32
        static let iconContainerSize: CGFloat = 52
        static let editBadgeSize: CGFloat = 22
        static let editBadgeBorder: CGFloat = 1
        static let saveErrorAlertId = "category_save_error"
    }
}

// MARK: - Private Methods

private extension AddCategoryScreen {
    func handleDeletionDismissed() {
        analytics.track(.sheetDismissed(screen: .deleteCategory))
        if didDelete {
            dismiss()
        }
    }
}

#if !os(Android)
#Preview {
    AddCategoryScreen(
        viewModel: AddCategoryViewModel(deps: PreviewAddCategoryDeps()),
        mode: .create
    )
}

private struct PreviewAddCategoryDeps: AddCategoryViewModelDeps {
    let createCategoryUseCase: CreateCategoryUseCase = CreateCategoryUseCaseImpl(repository: MockCategoryRepository())
    let updateCategoryUseCase: UpdateCategoryUseCase = UpdateCategoryUseCaseImpl(repository: MockCategoryRepository())
    let observeCategoriesUseCase: ObserveCategoriesUseCase = ObserveCategoriesUseCaseImpl(repository: MockCategoryRepository())
    let recordIconUsageUseCase: RecordIconUsageUseCase = PreviewRecordIconUsage()
}

private struct PreviewRecordIconUsage: RecordIconUsageUseCase {
    func execute(iconId: String) {}
}

private class MockCategoryRepository: CategoryRepository {
    func getCategories() async throws -> [SpendingCategory] { [] }
    func getTopLevelCategories() async throws -> [SpendingCategory] { [] }
    func getSubcategories(parentId: String) async throws -> [SpendingCategory] { [] }
    func getCategory(id: String) async throws -> SpendingCategory? { nil }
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
