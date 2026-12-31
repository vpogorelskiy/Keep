import FactoryKit

extension Container {
    public var voiceTransactionInterpreter: Factory<any VoiceTransactionInterpreting> {
        self {
            guard VoiceUITestScript.current == nil else { return RegexVoiceInterpreter() }
            return FallbackVoiceInterpreter(languageModel: Self.onDeviceLanguageModel)
        }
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
