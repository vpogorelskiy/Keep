/// A user action a tip waits for or teaches (ADR 0062). Features report it through
/// `FeatureTipEventReporting`; the Help module turns it into TipKit calls.
public enum FeatureTipEvent: Equatable, Sendable {
    /// A new transaction was saved from the Add Transaction form (not an edit). Counts toward
    /// the "Hold + to speak" and "Split a receipt" tips.
    case transactionSaved
    /// The voice sheet opened: the user knows the long press on +, so the "Hold + to speak" tip goes for good.
    case voiceInputOpened
    /// A split was saved: the "Split a receipt" tip goes for good.
    case splitSaved
}
