import CategoriesApi
import SwiftUI

/// Keeps the first category form the factory builds while the form is on screen.
///
/// The factory returns the form's view model twice: inside the view and as the context the router drives.
/// `State` stores the first pair and ignores the ones built when the host is created again, so the view and the
/// router keep sharing one view model. The factory and the view model's `init` can therefore run more than once:
/// they only store and bind.
struct CategoryFormHost<Content: View>: View {
    // MARK: - Constructors

    init(
        destination: CategoriesDestination,
        categoriesViewsFactory: CategoriesViewsFactory,
        @ViewBuilder content: @escaping (CategoryFormViewResult) -> Content
    ) {
        switch destination {
        case .add(let type):
            _form = State(initialValue: categoriesViewsFactory.buildAddCategoryView(prefillType: type))
        case .edit(let id):
            _form = State(initialValue: categoriesViewsFactory.buildEditCategoryView(categoryId: id))
        }
        self.content = content
    }

    // MARK: - UI Structure

    var body: some View {
        content(form)
    }

    // MARK: - Private Variables

    @State private var form: CategoryFormViewResult
    private let content: (CategoryFormViewResult) -> Content
}
