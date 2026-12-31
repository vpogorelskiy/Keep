import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreUI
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
    var availableVoiceLocales: [Locale] { Container.shared.availableVoiceLocales() }
    let deviceLocale = Locale.current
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
    var speechRecognizer: Factory<any SpeechRecognizing> {
        self {
            MainActor.assumeIsolated { () -> any SpeechRecognizing in
                if let scripted = ScriptedSpeechRecognizer.forUITest { return scripted }
                return SpeechRecognizerService()
            }
        }
    }

    /// The languages voice input offers: the curated ones this iOS version recognizes.
    var availableVoiceLocales: Factory<[Locale]> {
        self {
            MainActor.assumeIsolated {
                VoiceRecognitionLanguage.available(supported: SpeechRecognizerService.supportedLocales)
            }
        }
    }

    /// The speech recognition language chosen in Settings, read at the start of every capture.
    var voiceRecognitionLocale: Factory<Locale> {
        self {
            VoiceRecognitionLanguage.resolve(
                stored: self.userDefaultsStorage().voiceRecognitionLanguage,
                available: self.availableVoiceLocales(),
                deviceLocale: .current
            )
        }
    }

    /// Draft notifications and their permission (one object). UI tests get a silent one, so no
    /// permission alert covers the screen.
    var draftNotificationService: Factory<any DraftNotifying & NotificationAuthorizing> {
        self {
            MainActor.assumeIsolated {
                if CommandLine.arguments.contains(AppLaunchArguments.uiTesting) {
                    return SilentDraftNotifier()
                }
                return UserNotificationDraftNotifier()
            }
        }
        .singleton
    }

    var draftNotifier: Factory<any DraftNotifying> {
        self { self.draftNotificationService() }
    }

    /// The app's notification permission: Siri drafts and recurring reminders share it.
    var notificationAuthorization: Factory<any NotificationAuthorizing> {
        self { self.draftNotificationService() }
    }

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
