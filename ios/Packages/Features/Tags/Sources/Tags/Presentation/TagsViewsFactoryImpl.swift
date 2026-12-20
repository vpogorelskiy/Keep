import Analytics
import FactoryKit
import SwiftUI
import TagsApi

public protocol TagsViewsFactoryImplDeps {
    var analytics: any AnalyticsService { get }
}

public final class TagsViewsFactoryImpl: TagsViewsFactory {
    // MARK: - Constructors

    public init(deps: TagsViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - TagsViewsFactory

    @MainActor
    public func buildTagsPickerSheet(selectedTags: Binding<[String]>) -> AnyView {
        let viewModelDeps = ContainerTagsViewModelDeps(analytics: deps.analytics)
        let initialSelection = selectedTags.wrappedValue
        return AnyView(
            TagsPickerSheet(
                selectedTags: selectedTags,
                viewModel: TagsPickerViewModel(deps: viewModelDeps, selectedTags: initialSelection)
            )
        )
    }

    @MainActor
    public func buildTagsManagementView() -> AnyView {
        let viewModelDeps = ContainerTagsViewModelDeps(analytics: deps.analytics)
        return AnyView(TagsListScreen(viewModel: TagsListViewModel(deps: viewModelDeps)))
    }

    // MARK: - Private Variables

    private let deps: TagsViewsFactoryImplDeps
}

/// The ViewModels' use cases from this module's container, and the factory's analytics.
private struct ContainerTagsViewModelDeps: TagsListViewModelDeps, TagsPickerViewModelDeps {
    let analytics: any AnalyticsService

    var observeTagsUseCase: ObserveTagsUseCase { Container.shared.observeTagsUseCase() }
    var createTagUseCase: CreateTagUseCase { Container.shared.createTagUseCase() }
    var renameTagUseCase: RenameTagUseCase { Container.shared.renameTagUseCase() }
    var deleteTagUseCase: DeleteTagUseCase { Container.shared.deleteTagUseCase() }
    var getRecentTagsUseCase: GetRecentTagsUseCase { Container.shared.getRecentTagsUseCase() }
}
