import CoreUI
import CoreUtilities
import FactoryKit
import Foundation
import VoiceInputApi

extension Container {
    public var speechRecognizer: Factory<any SpeechRecognizing> {
        self {
            MainActor.assumeIsolated {
                if let script = VoiceUITestScript.current {
                    return ScriptedSpeechRecognizer(script: script)
                }
                return SpeechRecognizerService()
            }
        }
    }

    public var voiceTransactionInterpreter: Factory<any VoiceTransactionInterpreting> {
        self {
            guard VoiceUITestScript.current == nil else { return RegexVoiceInterpreter() }
            return FallbackVoiceInterpreter(languageModel: Self.onDeviceLanguageModel)
        }
    }

    /// The speech recognition language chosen in Settings, read at the start of every capture.
    public var voiceRecognitionLocale: Factory<Locale> {
        self { VoiceRecognitionLanguage.resolve(stored: self.userDefaultsStorage().voiceRecognitionLanguage) }
    }

    /// Draft notifications and their permission (one object). UI tests get a silent one, so no
    /// permission alert covers the screen.
    public var draftNotificationService: Factory<any DraftNotifying & NotificationAuthorizing> {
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

    public var draftNotifier: Factory<any DraftNotifying> {
        self { self.draftNotificationService() }
    }

    /// The app's notification permission: Siri drafts and recurring reminders share it.
    public var notificationAuthorization: Factory<any NotificationAuthorizing> {
        self { self.draftNotificationService() }
    }

    /// What Siri asks for after a shortcut phrase (ADR 0036).
    public var siriVoicePrompts: Factory<SiriVoicePrompts> {
        self { MainActor.assumeIsolated { SiriVoicePrompts() } }
            .singleton
    }

    private static var onDeviceLanguageModel: (any VoiceLanguageModelInterpreting)? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return FoundationModelsVoiceInterpreter()
        }
        #endif
        return nil
    }
}
