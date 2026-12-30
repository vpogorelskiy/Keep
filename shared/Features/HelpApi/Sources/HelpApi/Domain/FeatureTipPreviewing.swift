/// Settings › Developer: shows the tips again at their next trigger, whatever their rules, an earlier
/// dismissal or the one-tip-a-day limit (ADR 0062). Developer builds only offer it.
@MainActor
public protocol FeatureTipPreviewing: AnyObject {
    /// "Split a receipt" shows the next time Add Transaction opens; "Hold + to speak" after the next new
    /// transaction is saved.
    func previewOnNextTrigger()
}
