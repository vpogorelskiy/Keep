import SwiftUI
import TagsApi

final class MockTagsViewsFactory: TagsViewsFactory {
    func buildTagsPickerSheet(selectedTags: Binding<[String]>) -> AnyView {
        AnyView(Text("Tags"))
    }
    func buildTagsManagementView() -> AnyView {
        AnyView(Text("Tags"))
    }
}