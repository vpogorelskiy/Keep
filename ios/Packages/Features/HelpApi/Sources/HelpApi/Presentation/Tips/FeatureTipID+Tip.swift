import FactoryKit
import SwiftUI
import TipKit

public extension FeatureTipID {
    /// The TipKit tip behind the id: the one place that maps ids to tip types (ADR 0062). Help invalidates
    /// and shows tips for testing through it; features anchor them with `featureTip(_:arrowEdge:)`.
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

public extension View {
    /// Anchors the tip's popover on this view (ADR 0062), or its preview while one runs. Features anchor
    /// tips only through this, so they don't import TipKit or the tip types.
    func featureTip(_ id: FeatureTipID, arrowEdge: Edge) -> some View {
        modifier(FeatureTipAnchor(id: id, arrowEdge: arrowEdge))
    }
}

/// Observes the previews, so starting one replaces the anchored tip.
private struct FeatureTipAnchor: ViewModifier {
    // MARK: - Public Variables

    let id: FeatureTipID
    let arrowEdge: Edge

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        let tip = previews.tip(for: id)
        // A new id (a preview) gets a new popover, not the state of the tip it replaces.
        return content.anchoring(tip, arrowEdge: arrowEdge)
            .id(tip.id)
    }

    // MARK: - Private Variables

    @ObservedObject private var previews = Container.shared.featureTipPreviews()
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
