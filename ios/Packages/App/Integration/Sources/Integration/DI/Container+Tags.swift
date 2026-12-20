import Analytics
import FactoryKit
import Tags
import TagsApi

private struct ContainerTagsViewsFactoryDeps: TagsViewsFactoryImplDeps {
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

extension Container {
    var tagsViewsFactory: Factory<TagsViewsFactory> {
        self { TagsViewsFactoryImpl(deps: ContainerTagsViewsFactoryDeps()) }.shared
    }
}
