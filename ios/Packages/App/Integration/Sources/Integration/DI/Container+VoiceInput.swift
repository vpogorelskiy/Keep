import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreUtilities
import FactoryKit
import Foundation
import Tags
import TagsApi
import Transactions
import TransactionsApi
import VoiceInput
import VoiceInputApi

private struct ContainerVoiceInputViewsFactoryDeps: VoiceInputViewsFactoryImplDeps {
    var speechRecognizer: any SpeechRecognizing { Container.shared.speechRecognizer() }
    var voiceInterpreter: any VoiceTransactionInterpreting { Container.shared.voiceTransactionInterpreter() }
    var voiceRecognitionLocale: Locale { Container.shared.voiceRecognitionLocale() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getTagsUseCase: GetTagsUseCase { Container.shared.getTagsUseCase() }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { Container.shared.getDefaultAccountUseCase() }
    var analyticsService: any AnalyticsService { Container.shared.analyticsService() }
    var draftNotificationAuthorization: any NotificationAuthorizing {
        Container.shared.notificationAuthorization()
    }
}

private struct ContainerVoiceDraftCreatorDeps: VoiceTransactionDraftCreatorDeps {
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getTagsUseCase: GetTagsUseCase { Container.shared.getTagsUseCase() }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { Container.shared.getDefaultAccountUseCase() }
    var voiceInterpreter: any VoiceTransactionInterpreting { Container.shared.voiceTransactionInterpreter() }
}

@MainActor
private struct ContainerSiriVoiceEntryProcessorDeps: SiriVoiceEntryProcessorDeps {
    var getDraftsUseCase: GetDraftsUseCase { Container.shared.getDraftsUseCase() }
    var updatePendingDraftUseCase: UpdatePendingDraftUseCase { Container.shared.updatePendingDraftUseCase() }
    var deleteDraftUseCase: DeleteDraftUseCase { Container.shared.deleteDraftUseCase() }
    var voiceDraftCreator: any VoiceDraftCreating {
        VoiceTransactionDraftCreator(deps: ContainerVoiceDraftCreatorDeps())
    }
    var draftNotifier: any DraftNotifying { Container.shared.draftNotifier() }
    var analyticsService: any AnalyticsService { Container.shared.analyticsService() }
}

@MainActor
private struct ContainerSiriVoiceEntryRunnerDeps: SiriVoiceEntryRunnerDeps {
    var saveDraftUseCase: SaveDraftUseCase { Container.shared.saveDraftUseCase() }
    var siriVoiceEntryProcessor: SiriVoiceEntryProcessor { Container.shared.siriVoiceEntryProcessor() }
    var draftNotificationAuthorization: any NotificationAuthorizing {
        Container.shared.notificationAuthorization()
    }
    var backgroundTaskExtender: any BackgroundTaskExtending { Container.shared.backgroundTaskExtender() }
    var voiceRecognitionLocale: Locale { Container.shared.voiceRecognitionLocale() }
}

extension Container {
    /// One instance, so the Siri run and launch retries share the in-flight entries.
    var siriVoiceEntryProcessor: Factory<SiriVoiceEntryProcessor> {
        self { MainActor.assumeIsolated { SiriVoiceEntryProcessor(deps: ContainerSiriVoiceEntryProcessorDeps()) } }
            .singleton
    }

    /// Runs one Siri voice entry; used by the app's App Intents.
    var siriVoiceEntryRunner: Factory<SiriVoiceEntryRunner> {
        self { MainActor.assumeIsolated { SiriVoiceEntryRunner(deps: ContainerSiriVoiceEntryRunnerDeps()) } }
    }

    var voiceInputViewsFactory: Factory<VoiceInputViewsFactory> {
        self { MainActor.assumeIsolated { VoiceInputViewsFactoryImpl(deps: ContainerVoiceInputViewsFactoryDeps()) } }.shared
    }
}
