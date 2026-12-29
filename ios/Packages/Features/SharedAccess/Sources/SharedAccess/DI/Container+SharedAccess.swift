import Analytics
import CoreDomain
import CoreUtilities
import FactoryKit
import SharedAccessApi
import StorageApi

public extension Container {
    /// Replaces the data on this device with a copy of a space file that won't sync.
    var openSpaceCopyUseCase: Factory<OpenSpaceCopyUseCase> {
        self { OpenSpaceCopyUseCaseImpl(deps: SharedAccessOpenSpaceCopyDeps()) }
            .shared
    }
}

private struct SharedAccessOpenSpaceCopyDeps: OpenSpaceCopyUseCaseImplDeps {
    var cloudSharing: CloudSharingConfigurable { Container.shared.cloudSharingStorage() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var draftRepository: DraftRepository { Container.shared.draftRepository() }
    var recurringRuleRepository: RecurringRuleRepository { Container.shared.recurringRuleRepository() }
    var recurringReminderRepository: RecurringReminderRepository { Container.shared.recurringReminderRepository() }
    var favoriteRepository: FavoriteRepository { Container.shared.favoriteRepository() }
    var tagRepository: TagRepository { Container.shared.tagRepository() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}
