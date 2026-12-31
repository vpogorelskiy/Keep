import Assets
import Categories
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import SwiftUI

extension View {
    /// Resolves the category form pushed on `path` by the categories list.
    func categoriesRouter(path: Binding<NavigationPath>) -> some View {
        navigationDestination(for: CategoryFormDestination.self) { destination in
            CategoryFormHost(destination: destination, path: path)
        }
    }
}

/// The category form, for a new category or an existing one.
enum CategoryFormDestination: Hashable {
    case add(type: CategoryType)
    case edit(id: String)
}

/// The categories list for managing categories; its forms are pushed on `path`.
struct CategoriesListScreen: View {
    // MARK: - Public Variables

    @Binding var path: NavigationPath

    // MARK: - UI Structure

    var body: some View {
        Container.shared.categoriesViewsFactory().buildCategoriesListView()
            .actionHandler { action in
                switch action as? CategoriesActions {
                case .addCategory(let type):
                    path.append(CategoryFormDestination.add(type: type))
                case .editCategory(let id):
                    path.append(CategoryFormDestination.edit(id: id))
                case .selectCategory, nil:
                    break
                }
            }
    }
}

/// Keeps the first category form the factory builds while the form is on screen, and routes its pickers.
///
/// The view and the context the pickers write to belong to the same form, and the destination closure runs again on
/// every redraw.
struct CategoryFormHost: View {
    // MARK: - Constructors

    init(
        destination: CategoryFormDestination,
        path: Binding<NavigationPath>
    ) {
        _path = path
        let factory = Container.shared.categoriesViewsFactory()
        switch destination {
        case .add(let type):
            title = Strings.Common.addCategory
            _form = State(initialValue: factory.buildAddCategoryView(prefillType: type))
        case .edit(let id):
            title = Strings.Common.editCategory
            _form = State(initialValue: factory.buildEditCategoryView(categoryId: id))
        }
    }

    // MARK: - UI Structure

    var body: some View {
        form.view
            .navigationTitle(title)
            .iconPickerFormRouter(
                path: $path,
                isSelectIconAction: { ($0 as? AddCategoryActions) == .selectIcon },
                makeRequest: { form.context.iconPickerRequest(recentIconIds: $0) },
                onConfirm: { form.context.setSelectedIcon($0) }
            )
            .navigationDestination(for: AddCategoryActions.self) { action in
                switch action {
                case .selectParent:
                    Container.shared.categoriesViewsFactory().buildParentCategoryPicker(
                        configuration: form.context.parentPickerConfiguration
                    ) { parentId in
                        form.context.setSelectedParentCategoryId(parentId)
                        path.removeLastIfPresent()
                    }
                case .selectIcon:
                    // Never pushed: the icon picker is a sheet.
                    EmptyView()
                }
            }
    }

    // MARK: - Private Variables

    @State private var form: CategoryFormViewResult
    @Binding private var path: NavigationPath
    private let title: String
}
