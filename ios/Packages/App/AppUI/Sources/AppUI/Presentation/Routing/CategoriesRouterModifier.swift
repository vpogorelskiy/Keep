import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import SwiftUI

struct CategoriesRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>) {
        _path = path
    }

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: CategoriesDestination.self) { destination in
                switch destination {
                case .add(let type):
                    addCategoryDestinationView(prefillType: type)
                case .edit(let id):
                    editCategoryDestinationView(categoryId: id)
                }
            }
    }

    @Binding private var path: NavigationPath

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

private extension CategoriesRouterModifier {
    func addCategoryDestinationView(prefillType: CategoryType) -> some View {
        categoryFormDestinationView(deps.categoriesViewsFactory.buildAddCategoryView(prefillType: prefillType))
            .navigationTitle(Strings.Common.addCategory)
    }

    func editCategoryDestinationView(categoryId: String) -> some View {
        categoryFormDestinationView(deps.categoriesViewsFactory.buildEditCategoryView(categoryId: categoryId))
            .navigationTitle(Strings.Common.editCategory)
    }

    func categoryFormDestinationView(_ result: CategoryFormViewResult) -> some View {
        let context = result.context
        return result.view
            .iconPickerFormRouting(
                path: $path,
                isSelectIconAction: { ($0 as? AddCategoryActions) == .selectIcon },
                makeRequest: { context.iconPickerRequest(recentIconIds: $0) },
                onConfirm: { context.setSelectedIcon($0) }
            )
            .navigationDestination(for: AddCategoryActions.self) { action in
                switch action {
                case .selectParent:
                    deps.categoriesViewsFactory.buildParentCategoryPicker(
                        configuration: context.parentPickerConfiguration
                    ) { parentId in
                        context.setSelectedParentCategoryId(parentId)
                        path.removeLastIfPresent()
                    }
                case .selectIcon:
                    // Never pushed: `iconPickerFormRouting` presents it as a sheet.
                    EmptyView()
                }
            }
    }

}

extension View {
    func categoriesRouter(path: Binding<NavigationPath>) -> some View {
        modifier(CategoriesRouterModifier(path: path))
    }
}
