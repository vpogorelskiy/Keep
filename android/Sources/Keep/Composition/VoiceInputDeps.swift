import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreUtilities
import FactoryKit
import Foundation
import SpeechInput
import Tags
import TagsApi
import VoiceInput
import VoiceInputApi

extension Container {
    var voiceInputViewsFactory: Factory<VoiceInputViewsFactory> {
        self { MainActor.assumeIsolated { VoiceInputViewsFactoryImpl(deps: AndroidVoiceInputViewsFactoryDeps()) } }.shared
    }

    var speechRecognizer: Factory<any SpeechRecognizing> {
        self { MainActor.assumeIsolated { AndroidSpeechRecognizer(service: AndroidSpeechService()) } }
    }

    /// The speech recognition language chosen in Settings, read at the start of every capture.
    var voiceRecognitionLocale: Factory<Locale> {
        self {
            VoiceRecognitionLanguage.resolve(
                stored: self.userDefaultsStorage().voiceRecognitionLanguage,
                available: VoiceRecognitionLanguage.available(supported: nil),
                deviceLocale: DeviceLocale.current ?? .app
            )
        }
    }
}

/// What voice input reads from other features; iOS has Integration's `Container+VoiceInput`.
private struct AndroidVoiceInputViewsFactoryDeps: VoiceInputViewsFactoryImplDeps {
    /// Android tells an engine's languages only from version 13 on, so all are offered; one the phone can't
    /// recognize ends in the sheet's "Can't recognize speech" state.
    let availableVoiceLocales = VoiceRecognitionLanguage.available(supported: nil)
    /// Android has no Siri drafts to announce, so voice input doesn't ask to show notifications.
    let draftNotificationAuthorization: any NotificationAuthorizing = SilentDraftNotifier()

    var deviceLocale: Locale { DeviceLocale.current ?? .app }
    var speechRecognizer: any SpeechRecognizing { Container.shared.speechRecognizer() }
    var voiceInterpreter: any VoiceTransactionInterpreting { Container.shared.voiceTransactionInterpreter() }
    var voiceRecognitionLocale: Locale { Container.shared.voiceRecognitionLocale() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getTagsUseCase: GetTagsUseCase { Container.shared.getTagsUseCase() }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { Container.shared.getDefaultAccountUseCase() }
    var analyticsService: any AnalyticsService { Container.shared.analyticsService() }
}
