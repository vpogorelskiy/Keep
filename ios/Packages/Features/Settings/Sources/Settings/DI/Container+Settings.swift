import Analytics
import FactoryKit
import SettingsApi
import StorageApi

extension Container {
    // Views factory is registered in Integration (composition root).

    public var configureCloudSharingUseCase: Factory<ConfigureCloudSharingUseCase> {
        self { ConfigureCloudSharingUseCaseImpl(cloudSharing: self.cloudSharingStorage()) }
            .shared
    }

    public var disableCloudSharingUseCase: Factory<DisableCloudSharingUseCase> {
        self { DisableCloudSharingUseCaseImpl(cloudSharing: self.cloudSharingStorage()) }
            .shared
    }

    public var openSharedFileUseCase: Factory<OpenSharedFileUseCase> {
        self {
            OpenSharedFileUseCaseImpl(
                cloudSharing: self.cloudSharingStorage(),
                documentRecovery: self.documentRecovery(),
                draftRepository: self.draftRepository(),
                recurringRuleRepository: self.recurringRuleRepository(),
                recurringReminderRepository: self.recurringReminderRepository(),
                analytics: self.analyticsService()
            )
        }
            .shared
    }

    public var eraseDataUseCase: Factory<EraseDataUseCase> {
        self {
            EraseDataUseCaseImpl(
                cloudSharing: self.cloudSharingStorage(),
                favoriteRepository: self.favoriteRepository(),
                draftRepository: self.draftRepository(),
                recurringRuleRepository: self.recurringRuleRepository(),
                recurringReminderRepository: self.recurringReminderRepository(),
                documentRecovery: self.documentRecovery()
            )
        }
            .shared
    }

    // importTransactionsUseCase, exportTransactionsUseCase, exportExampleCSVUseCase,
    // and seedDefaultDataUseCase are registered in their own modules (Export, Integration).
}
