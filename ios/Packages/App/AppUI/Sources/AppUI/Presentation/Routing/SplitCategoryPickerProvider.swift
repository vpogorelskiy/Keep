import Assets
import CoreDomain
import CoreUI
import SwiftUI
import TransactionsApi

/// The category picker for the split sheets (Add Category, Assign remaining). Those sheets sit over
/// the transaction form, so the picker brings its own navigation stack and close button; adding or
/// editing a category from it pushes onto that stack.
public struct AppSplitCategoryPickerProvider: SplitCategoryPickerProviding {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func categoryPicker(type: CategoryType, onSelect: @escaping (String) -> Void) -> AnyView {
        AnyView(SplitCategoryPickerStack(type: type, onSelect: onSelect))
    }
}

private struct SplitCategoryPickerStack: View {
    let type: CategoryType
    let onSelect: (String) -> Void

    var body: some View {
        BaseNavigationScreen(leadingButtonStyle: .close) { path in
            FormPickerScreens(path: path).categorySelectionScreen(
                title: Strings.Common.category,
                filteredBy: type,
                shortcutType: type
            ) { id in
                onSelect(id)
            }
            .categoriesRouter(path: path)
        }
    }
}
