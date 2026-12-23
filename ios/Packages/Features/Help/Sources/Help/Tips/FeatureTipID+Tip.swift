import HelpApi
import TipKit

extension FeatureTipID {
    /// The TipKit tip behind the id: the one place that maps ids to tip types (ADR 0062). Anchoring,
    /// invalidation and the testing overrides go through it.
    var tip: any Tip {
        tip(previewID: nil)
    }

    /// The tip, or its preview under `previewID` (`FeatureTipPreviews`).
    func tip(previewID: String?) -> any Tip {
        switch self {
        case .holdToSpeak: HoldToSpeakTip(previewID: previewID)
        case .splitReceipt: SplitReceiptTip(previewID: previewID)
        }
    }
}
