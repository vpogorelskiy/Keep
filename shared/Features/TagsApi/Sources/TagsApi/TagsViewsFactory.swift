import SwiftUI

/// Builds the tag screens.
public protocol TagsViewsFactory {
    func buildTagsPickerSheet(selectedTags: Binding<[String]>) -> AnyView
    /// Builds the tag management screen for pushing onto an existing navigation stack
    /// (it has no `NavigationStack` or close button of its own).
    func buildTagsManagementView() -> AnyView
}
