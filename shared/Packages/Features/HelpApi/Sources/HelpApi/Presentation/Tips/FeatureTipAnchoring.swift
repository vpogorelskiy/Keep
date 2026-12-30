import CoreUtilities
import SwiftUI

/// Draws the tips' popovers with the platform's tip framework (ADR 0062).
///
/// Features don't call it: they anchor a tip with ``featureTip(_:arrowEdge:)``, which reads it from
/// ``SwiftUI/EnvironmentValues/featureTipAnchoring``. On iOS it is Help's TipKit one; Integration puts it into
/// the environment at the app's root.
@MainActor
public protocol FeatureTipAnchoring: AnyObject {
    /// Returns `content` with the tip's popover anchored on it; the tip's own rules decide when it shows.
    func anchor(
        _ content: AnyView,
        tip id: FeatureTipID,
        arrowEdge: Edge
    ) -> AnyView
}

public extension EnvironmentValues {
    /// The platform's tips; set once at the app's root.
    ///
    /// Without one (Android, previews, a root that forgot it) no tip shows.
    var featureTipAnchoring: any FeatureTipAnchoring {
        get { self[FeatureTipAnchoringKey.self] }
        set { self[FeatureTipAnchoringKey.self] = newValue }
    }
}

// MARK: - Environment Key

private struct FeatureTipAnchoringKey: EnvironmentKey {
    static var defaultValue: any FeatureTipAnchoring {
        MainActor.assumeIsolated { MissingFeatureTipAnchoring() }
    }
}

// MARK: - Missing Anchoring

/// Stands in until the root sets the anchoring: no tip shows.
///
/// On Android that is its normal state, so nothing is logged. On Apple it means the root forgot the hook, so
/// it is logged once per tip: a tip that never appears is otherwise silent.
private final class MissingFeatureTipAnchoring: FeatureTipAnchoring {
    // MARK: - Public Methods

    func anchor(
        _ content: AnyView,
        tip id: FeatureTipID,
        arrowEdge: Edge
    ) -> AnyView {
        #if !os(Android)
        Logger.shared.error(
            "[FeatureTip] No feature tip anchoring for \(id.rawValue): set \\.featureTipAnchoring at the root"
        )
        #endif
        return content
    }
}
