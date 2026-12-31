import Assets
import CoreDomain
import Foundation

/// What Siri asks after the shortcut phrase. The first few times it includes an example of what
/// to say; after that only the short question for the shortcut's type ("What did you spend?").
/// The count is shared by all shortcuts.
@MainActor
public final class SiriVoicePrompts {
    // MARK: - Public Variables

    /// How many Siri entries get the prompt with an example.
    public static let standardFullPromptLimit = 3

    // MARK: - Constructors

    // `Foundation.`: a Skip module has an internal `UserDefaults` of its own on Android.
    public init(
        defaults: Foundation.UserDefaults = .standard,
        fullPromptLimit: Int = SiriVoicePrompts.standardFullPromptLimit
    ) {
        self.defaults = defaults
        self.fullPromptLimit = fullPromptLimit
    }

    // MARK: - Public Methods

    /// Takes the question for the next Siri entry and counts it as shown, so call it once per entry.
    ///
    /// `type` is the shortcut's type, `nil` for the general one.
    public func takePrompt(for type: TransactionType?) -> String {
        let shown = defaults.integer(forKey: Constants.shownCountKey)
        defaults.set(shown + 1, forKey: Constants.shownCountKey)
        let question = Self.question(for: type)
        guard shown < fullPromptLimit else { return question }
        return Strings.VoiceInput.siriPromptWithExample(question: question, example: Self.example(for: type))
    }

    // MARK: - Private Variables

    private let defaults: Foundation.UserDefaults
    private let fullPromptLimit: Int

    // MARK: - Constants

    private enum Constants {
        static let shownCountKey = "siriVoice.promptsShown"
    }
}

// MARK: - Private Methods

private extension SiriVoicePrompts {
    static func question(for type: TransactionType?) -> String {
        switch type {
        case .none:
            Strings.VoiceInput.siriPromptAny
        case .expense:
            Strings.VoiceInput.siriPromptExpense
        case .income:
            Strings.VoiceInput.siriPromptIncome
        case .transfer:
            Strings.VoiceInput.siriPromptTransfer
        }
    }

    static func example(for type: TransactionType?) -> String {
        switch type {
        case .none, .expense:
            Strings.VoiceInput.siriPromptExampleExpense
        case .income:
            Strings.VoiceInput.siriPromptExampleIncome
        case .transfer:
            Strings.VoiceInput.siriPromptExampleTransfer
        }
    }
}
