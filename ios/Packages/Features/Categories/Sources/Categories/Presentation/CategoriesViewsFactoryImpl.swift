import CategoriesApi
import CoreDomain
import FactoryKit
import SwiftUI

public final class CategoriesViewsFactoryImpl: CategoriesViewsFactory {
    // MARK: - Constructors

    public init() {}

    // MARK: - CategoriesViewsFactory

    public func buildCategoriesListView() -> AnyView {
        let viewModel = Container.shared.categoriesViewModel()
        return AnyView(CategoriesScreen(viewModel: viewModel))
    }

    public func buildAddCategoryView(prefillType: CategoryType) -> CategoryFormViewResult {
        let viewModel = Container.shared.newAddCategoryViewModel(prefillType)
        let view = AddCategoryScreen(viewModel: viewModel, mode: .create)
        return CategoryFormViewResult(view: AnyView(view), context: viewModel)
    }

    public func buildEditCategoryView(categoryId: String) -> CategoryFormViewResult {
        let viewModel = Container.shared.editAddCategoryViewModel(categoryId)
        let view = AddCategoryScreen(viewModel: viewModel, mode: .edit)
        return CategoryFormViewResult(view: AnyView(view), context: viewModel)
    }

    public func buildParentCategoryPicker(
        configuration: ParentCategoryPickerConfiguration,
        onSelect: @escaping (String?) -> Void
    ) -> AnyView {
        AnyView(ParentCategoryPickerScreen(configuration: configuration, onSelect: onSelect))
    }

    public func buildCategorySelectionView(filteredBy: CategoryType?, newCategoryShortcutType: CategoryType) -> AnyView {
        let viewModel = Container.shared.filteredCategoriesViewModel(
            CategorySelectionListConfig(
                filteredBy: filteredBy,
                newCategoryShortcutType: newCategoryShortcutType
            )
        )
        return AnyView(CategoriesScreen(viewModel: viewModel, mode: .select))
    }
}
