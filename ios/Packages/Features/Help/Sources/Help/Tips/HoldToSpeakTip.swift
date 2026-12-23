import Assets
import HelpApi
import SwiftUI
import TipKit

/// Points at the tab bar + once two transactions were saved from the form: holding + opens voice input.
///
/// Gone for good once the voice sheet opens (`FeatureTipEvent.voiceInputOpened`).
struct HoldToSpeakTip: Tip {
    // MARK: - Public Variables

    /// A preview (Settings › Developer) has an id of its own, so TipKit treats it as a new tip.
    var id: String {
        previewID ?? FeatureTipID.holdToSpeak.rawValue
    }

    var title: Text {
        Text(Strings.Help.holdToSpeakTitle)
    }

    var message: Text? {
        Text(Strings.Help.holdToSpeakMessage)
    }

    var image: Image? {
        Image(icon: Icons.VoiceInput.microphone)
    }

    /// A preview has no rules: it shows at its next trigger.
    var rules: [Rule] {
        guard previewID == nil else { return [] }
        // Shown once two transactions were saved. `#Rule` accepts only a literal count, not a named
        // constant.
        return [#Rule(FeatureTipRuleEvents.transactionSaved) { $0.donations.count >= 2 }]
    }

    /// A preview shows at its next trigger, even when another tip showed today.
    var options: [any TipOption] {
        guard previewID != nil else { return [] }
        return [Tips.IgnoresDisplayFrequency(true)]
    }

    // MARK: - Constructors

    /// - Parameter previewID: a preview's TipKit id (`FeatureTipPreviews`); `nil` for the tip itself.
    init(previewID: String? = nil) {
        self.previewID = previewID
    }

    // MARK: - Private Variables

    private let previewID: String?
}
