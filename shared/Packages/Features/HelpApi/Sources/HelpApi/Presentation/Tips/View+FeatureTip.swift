import SwiftUI

public extension View {
    /// Anchors the tip's popover on this view (ADR 0062), or its preview while one runs. Features anchor
    /// tips only through this, so they don't import the platform's tip framework.
    func featureTip(_ id: FeatureTipID, arrowEdge: Edge) -> some View {
        modifier(FeatureTipModifier(id: id, arrowEdge: arrowEdge))
    }
}

// Internal, because Skip can't bridge private views.
/// Hands the view to the ``FeatureTipAnchoring`` in the environment; without one, it stays as it is.
///
/// One branch, so the anchored view keeps its identity when the anchoring appears or disappears.
struct FeatureTipModifier: ViewModifier {
    // MARK: - Public Variables

    let id: FeatureTipID
    let arrowEdge: Edge

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        anchoring.anchor(AnyView(content), tip: id, arrowEdge: arrowEdge)
    }

    // MARK: - Private Variables

    @Environment(\.featureTipAnchoring)
    private var anchoring
}
