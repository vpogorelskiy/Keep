import CoreDomain
import IconPickerApi
import SwiftUI

/// Parameters for building a filtered categories list (e.g. transaction category picker).
public struct CategorySelectionListConfig: Hashable, Sendable {
    // MARK: - Public Variables

    public let filteredBy: CategoryType?
    public let newCategoryShortcutType: CategoryType
    /// Hidden together with their subcategories (e.g. a category that is being deleted).
    public let excludedCategoryIds: Set<String>

    // MARK: - Constructors

    public init(
        filteredBy: CategoryType?,
        newCategoryShortcutType: CategoryType,
        excludedCategoryIds: Set<String> = []
    ) {
        self.filteredBy = filteredBy
        self.newCategoryShortcutType = newCategoryShortcutType
        self.excludedCategoryIds = excludedCategoryIds
    }
}

/// Context for wiring parent-category and icon selection when the add/edit category form is shown by a router.
public protocol CategoryFormContext: AnyObject {
    func setSelectedParentCategoryId(_ id: String?)
    func setSelectedIcon(_ id: String)
    /// What the icon picker sheet shows for this form; the router supplies the recently used icons.
    func iconPickerRequest(recentIconIds: [String]) -> IconPickerRequest
    var selectedIconId: String { get }
    var parentPickerConfiguration: ParentCategoryPickerConfiguration { get }
    /// The category type this form is editing (the type's fixed once a category exists).
    var newCategoryShortcutType: CategoryType { get }
}

/// Eligible choices are supplied by the form, preserving type and hierarchy constraints.
public struct ParentCategoryPickerConfiguration {
    // MARK: - Public Variables

    public let categories: [SpendingCategory]
    public let selectedId: String?
    public let type: CategoryType

    // MARK: - Constructors

    public init(
        categories: [SpendingCategory],
        selectedId: String?,
        type: CategoryType
    ) {
        self.categories = categories
        self.selectedId = selectedId
        self.type = type
    }
}

/// Result of building the add/edit category form view; carries the view and context for selection callbacks.
public struct CategoryFormViewResult {
    public let view: AnyView
    public let context: CategoryFormContext

    public init(view: AnyView, context: CategoryFormContext) {
        self.view = view
        self.context = context
    }
}

/// Factory for building Categories feature views. Used by routers to obtain view instances while keeping action handling in the router.
public protocol CategoriesViewsFactory {
    /// Builds the main categories list screen.
    func buildCategoriesListView() -> AnyView

    /// Builds the add-category form (new category).
    func buildAddCategoryView(prefillType: CategoryType) -> CategoryFormViewResult

    /// Builds the edit-category form for an existing category.
    func buildEditCategoryView(categoryId: String) -> CategoryFormViewResult

    /// Builds the Parent Category picker of the Add/Edit form; `onSelect` gets `nil` for None.
    func buildParentCategoryPicker(
        configuration: ParentCategoryPickerConfiguration,
        onSelect: @escaping (String?) -> Void
    ) -> AnyView

    /// Builds the category selection view (for picking a category for a transaction or favorite).
    /// - Parameters:
    ///   - filteredBy: When non-`nil`, only categories of that type are listed. When `nil`, all types are shown.
    ///   - newCategoryShortcutType: Stored by the list; selection lists currently offer no Add.
    func buildCategorySelectionView(filteredBy: CategoryType?, newCategoryShortcutType: CategoryType) -> AnyView
}
