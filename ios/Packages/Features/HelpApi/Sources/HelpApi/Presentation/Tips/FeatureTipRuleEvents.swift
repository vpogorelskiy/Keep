import TipKit

/// The TipKit events the tips' rules count (not to be confused with `FeatureTipEvent`, what features
/// report). Public only so Help's `FeatureTipsController` can donate them when a feature reports through
/// `FeatureTipEventReporting`; features never donate them directly.
public enum FeatureTipRuleEvents {
    /// `FeatureTipEvent.transactionSaved`.
    public static let transactionSaved = Tips.Event(id: "transaction-saved")
}
