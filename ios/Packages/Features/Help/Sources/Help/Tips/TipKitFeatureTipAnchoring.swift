import HelpApi
import SwiftUI
import TipKit

/// Anchors the tips as TipKit popovers (ADR 0062).
final class TipKitFeatureTipAnchoring: FeatureTipAnchoring {
    // MARK: - Public Variables

    /// The previews `FeatureTipsController` starts.
    let previews: FeatureTipPreviews

    // MARK: - Constructors

    init(previews: FeatureTipPreviews) {
        self.previews = previews
    }

    // MARK: - Public Methods

    func anchor(
        _ content: AnyView,
        tip id: FeatureTipID,
        arrowEdge: Edge
    ) -> AnyView {
        AnyView(content.modifier(TipKitPopoverAnchor(id: id, arrowEdge: arrowEdge, previews: previews)))
    }
}

/// Observes the previews, so starting one replaces the anchored tip.
private struct TipKitPopoverAnchor: ViewModifier {
    // MARK: - Public Variables

    let id: FeatureTipID
    let arrowEdge: Edge
    @ObservedObject var previews: FeatureTipPreviews

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        let tip = previews.tip(for: id)
        // A new id (a preview) gets a new popover, not the state of the tip it replaces.
        return content.anchoring(tip, arrowEdge: arrowEdge)
            .id(tip.id)
    }
}

// MARK: - Private Methods

private extension View {
    /// Opens the `any Tip`: on iOS 17 `popoverTip` takes only a concrete tip type (the overloads that take
    /// `any Tip` need iOS 18 or later). `AnyView` because the opened type can't leave this function.
    ///
    /// From iOS 26 the arrow edge is a requirement (`arrowEdges`), not a preference. As a preference, UIKit
    /// put the split tip beside its button, near the screen edge, after sizing the popover for full width,
    /// so the message's last line fell out of the bubble.
    func anchoring<T: Tip>(
        _ tip: T,
        arrowEdge: Edge
    ) -> AnyView {
        if #available(iOS 26, *) {
            AnyView(popoverTip(tip, arrowEdges: Edge.Set(arrowEdge)))
        } else {
            AnyView(popoverTip(tip, arrowEdge: arrowEdge))
        }
    }
}
