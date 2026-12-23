import Assets
import CategoriesApi
import Combine
import CoreDomain
import CoreUtilities
import Foundation
import IconPickerApi
import Icons

public protocol AddCategoryViewModelDeps {
    var createCategoryUseCase: CreateCategoryUseCase { get }
    var updateCategoryUseCase: UpdateCategoryUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var recordIconUsageUseCase: RecordIconUsageUseCase { get }
}

/// State and actions of the category form, for creating and editing.
@MainActor
public final class AddCategoryViewModel: ObservableObject {
    public typealias Deps = AddCategoryViewModelDeps

    // MARK: - Public Variables

    @Published public var name: String = ""
    @Published public var selectedIcon: String = CatalogIconID.category
    @Published public var selectedParentCategoryId: String?
    @Published public var type: CategoryType = .expense {
        didSet {
            if let originalType, type != originalType {
                type = originalType
                return
            }
            if let parentId = selectedParentCategoryId,
               let parent = allCategories.first(where: { $0.id == parentId }),
               parent.type != type {
                selectedParentCategoryId = nil
            }
            refreshAvailableParentCategories()
        }
    }
    @Published public private(set) var state: CategoryFormViewState = .editing
    @Published public private(set) var allCategories: [SpendingCategory] = []
    @Published public private(set) var availableParentCategories: [SpendingCategory] = []
    public private(set) var editingCategoryId: String?

    public var isFormValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var isSubcategory: Bool {
        selectedParentCategoryId != nil
    }

    /// A category that already has children must stay a root (2-level hierarchy), so it
    /// can't be given a parent. New categories (no id yet) can always choose a parent.
    public var canChooseParent: Bool {
        guard let editingCategoryId else { return true }
        return !allCategories.contains { $0.parentCategoryId == editingCategoryId }
    }

    public var selectedParentCategory: SpendingCategory? {
        guard let parentId = selectedParentCategoryId else {
            return nil
        }
        return allCategories.first { $0.id == parentId }
    }

    /// Parent choices already match this type; an edited category keeps its original type.
    public var newCategoryShortcutType: CategoryType {
        originalType ?? type
    }

    // MARK: - Constructors

    public init(
        deps: Deps,
        categoryId: String? = nil,
        prefillType: CategoryType? = nil
    ) {
        self.deps = deps
        self.editingCategoryId = categoryId
        if categoryId == nil, let prefillType {
            self.type = prefillType
        }

        deps.observeCategoriesUseCase.execute()
            .sink { @Sendable [weak self] categories in
                // Repositories can emit from their persistence queue. Keep initial/main-thread
                // delivery synchronous while crossing to the main actor for background updates.
                if Thread.isMainThread {
                    MainActor.assumeIsolated { self?.applyCategories(categories) }
                } else {
                    Task { @MainActor [weak self] in self?.applyCategories(categories) }
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Public Methods

    public func loadCategory(_ category: SpendingCategory) {
        applyLoadedCategory(category)
        refreshAvailableParentCategories()
    }

    public func loadAvailableParentCategories() {
        refreshAvailableParentCategories()
    }

    public func save() {
        guard state != .saving, validate() else { return }

        state = .saving

        Task {
            do {
                let category = SpendingCategory(
                    id: editingCategoryId ?? UUID().uuidString,
                    name: name.normalizedEntityName,
                    parentCategoryId: selectedParentCategoryId,
                    icon: selectedIcon,
                    type: newCategoryShortcutType
                )

                if editingCategoryId != nil {
                    try await deps.updateCategoryUseCase.execute(category: category)
                } else {
                    try await deps.createCategoryUseCase.execute(category: category)
                }

                deps.recordIconUsageUseCase.execute(iconId: selectedIcon)
                state = .saved
                Logger.shared.info("Category saved: \(category.name)")
            } catch {
                state = .error(error.localizedDescription)
                Logger.shared.error("Failed to save category: \(error)")
            }
        }
    }

    public func setSelectedParentCategoryId(_ id: String?) {
        guard id == nil || (canChooseParent && availableParentCategories.contains { $0.id == id }) else { return }
        selectedParentCategoryId = id
        refreshAvailableParentCategories()
    }

    public func clearParentCategory() {
        selectedParentCategoryId = nil
        refreshAvailableParentCategories()
    }

    public func clearError() {
        state = .editing
    }

    public func resetForm() {
        editingCategoryId = nil
        originalType = nil
        hasLoadedCategory = false
        name = ""
        selectedIcon = CatalogIconID.category
        selectedParentCategoryId = nil
        type = .expense
        state = .editing
        refreshAvailableParentCategories()
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var cancellables = Set<AnyCancellable>()
    private var originalType: CategoryType?
    private var hasLoadedCategory = false
}

// MARK: - CategoryFormContext

extension AddCategoryViewModel: CategoryFormContext {
    public func setSelectedIcon(_ id: String) {
        selectedIcon = id
    }

    public var selectedIconId: String {
        selectedIcon
    }

    public func iconPickerRequest(recentIconIds: [String]) -> IconPickerRequest {
        IconPickerRequest(
            currentIconId: selectedIcon,
            name: name,
            subtitle: selectedParentCategory?.name,
            suggestionFallbackName: selectedParentCategory?.name,
            suggestionContext: IconSuggestionContext(
                parentIconId: selectedParentCategory?.icon,
                isIncome: newCategoryShortcutType == .income,
                siblingIconIds: siblingIconIds
            ),
            recentIconIds: recentIconIds,
            sectionOrder: .category
        )
    }

    public var parentPickerConfiguration: ParentCategoryPickerConfiguration {
        ParentCategoryPickerConfiguration(
            categories: canChooseParent
                ? availableParentCategories.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                : [],
            selectedId: selectedParentCategoryId,
            type: type
        )
    }
}

// MARK: - Private Methods

private extension AddCategoryViewModel {
    /// Icons of the other categories at the same level, under the same parent.
    var siblingIconIds: [String] {
        allCategories
            .filter {
                $0.id != editingCategoryId
                    && $0.parentCategoryId == selectedParentCategoryId
                    && $0.type == newCategoryShortcutType
            }
            .compactMap(\.icon)
    }

    func applyCategories(_ categories: [SpendingCategory]) {
        allCategories = categories
        if !hasLoadedCategory, let editingCategoryId,
           let category = categories.first(where: { $0.id == editingCategoryId }) {
            applyLoadedCategory(category)
        }
        refreshAvailableParentCategories()
    }

    func applyLoadedCategory(_ category: SpendingCategory) {
        editingCategoryId = category.id
        originalType = category.type
        hasLoadedCategory = true
        name = category.name
        selectedIcon = category.icon ?? Icons.Categories.default
        selectedParentCategoryId = category.parentCategoryId
        type = category.type
    }

    func refreshAvailableParentCategories() {
        availableParentCategories = allCategories.filter { candidate in
            guard candidate.isTopLevel else { return false }
            guard candidate.id != editingCategoryId else { return false }
            return candidate.type == newCategoryShortcutType
        }
    }

    func validate() -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedName.isEmpty {
            state = .error(Strings.Categories.errorEmptyName)
            return false
        }

        return true
    }
}
