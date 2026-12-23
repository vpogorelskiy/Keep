import Assets
import HelpApi
import SwiftUI
import TipKit

/// Points at the split button in Add Transaction once four transactions were saved from the form: one
/// receipt can be split across categories. Gone for good once a split is saved (`FeatureTipEvent.splitSaved`).
struct SplitReceiptTip: Tip {
    // MARK: - Public Variables

    /// A preview (Settings › Developer) has an id of its own, so TipKit treats it as a new tip.
    var id: String {
        previewID ?? FeatureTipID.splitReceipt.rawValue
    }

    var title: Text {
        Text(Strings.Help.splitReceiptTitle)
    }

    var message: Text? {
        Text(Strings.Help.splitReceiptMessage)
    }

    var image: Image? {
        Image(customSymbol: Icons.Transactions.split)
    }

    /// A preview has no rules: it shows at its next trigger.
    var rules: [Rule] {
        guard previewID == nil else { return [] }
        // Shown once four transactions were saved. `#Rule` accepts only a literal count, not a named
        // constant.
        return [#Rule(FeatureTipRuleEvents.transactionSaved) { $0.donations.count >= 4 }]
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
