import SwiftUI

public extension View {
    /// Anchors the tip's popover on this view (ADR 0062), or its preview while one runs. Features anchor
    /// tips only through this, so they don't import the platform's tip framework.
    func featureTip(_ id: FeatureTipID, arrowEdge: Edge) -> some View {
        modifier(FeatureTipModifier(id: id, arrowEdge: arrowEdge))
    }
}

/// Hands the view to the ``FeatureTipAnchoring`` in the environment; without one, leaves it as it is.
///
/// Internal, because Skip can't bridge private views.
struct FeatureTipModifier: ViewModifier {
    // MARK: - Public Variables

    let id: FeatureTipID
    let arrowEdge: Edge

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        // Set once at the root, so the branch never changes while the view is on screen.
        if let anchoring {
            anchoring.anchor(AnyView(content), tip: id, arrowEdge: arrowEdge)
        } else {
            content
        }
    }

    // MARK: - Private Variables

    @Environment(\.featureTipAnchoring)
    private var anchoring
}
