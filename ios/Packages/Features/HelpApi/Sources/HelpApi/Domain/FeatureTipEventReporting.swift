/// Reports user actions to the tips (ADR 0062). Features get it through their Deps, so their tests can
/// check what they report without TipKit.
@MainActor
public protocol FeatureTipEventReporting: AnyObject {
    func report(_ event: FeatureTipEvent)
}
