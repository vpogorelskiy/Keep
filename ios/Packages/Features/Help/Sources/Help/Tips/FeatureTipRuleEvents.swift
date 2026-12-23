import TipKit

/// The TipKit events the tips' rules count (not to be confused with `FeatureTipEvent`, what features
/// report). `FeatureTipsController` donates them when a feature reports through `FeatureTipEventReporting`.
enum FeatureTipRuleEvents {
    /// `FeatureTipEvent.transactionSaved`.
    static let transactionSaved = Tips.Event(id: "transaction-saved")
}
