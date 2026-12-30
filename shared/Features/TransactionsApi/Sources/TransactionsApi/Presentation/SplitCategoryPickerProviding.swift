import CoreDomain
import SwiftUI

/// Builds the category picker shown from the split sheets (Add Category, Assign remaining).
///
/// Those sheets sit over the transaction form, so the picker can't be pushed on the form's navigation
/// path. The composition root (Integration) provides a self-contained picker with its own navigation
/// stack and close button, so adding or editing a category from it still works.
public protocol SplitCategoryPickerProviding {
    /// Returns the picker for categories of `type`.
    ///
    /// - Parameters:
    ///   - type: The type of the categories to list, expense or income.
    ///   - onSelect: Called with the picked category id. The caller dismisses the picker.
    @MainActor
    func categoryPicker(type: CategoryType, onSelect: @escaping (String) -> Void) -> AnyView
}
