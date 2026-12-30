import FactoryKit
import SettingsApi
import StorageApi

extension Container {
    // Views factory is registered in Integration (composition root).

    public var disableCloudSharingUseCase: Factory<DisableCloudSharingUseCase> {
        self { DisableCloudSharingUseCaseImpl(cloudSharing: self.cloudSharingStorage()) }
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
