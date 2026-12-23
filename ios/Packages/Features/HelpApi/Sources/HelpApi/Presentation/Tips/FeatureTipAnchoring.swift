import SwiftUI

/// Draws the tips' popovers with the platform's tip framework (ADR 0062).
///
/// Features don't call it: they anchor a tip with `featureTip(_:arrowEdge:)`, which reads it from
/// ``SwiftUI/EnvironmentValues/featureTipAnchoring``. On iOS it is Help's TipKit one; Integration puts it into
/// the environment at the app's root.
@MainActor
public protocol FeatureTipAnchoring {
    /// Returns `content` with the tip's popover anchored on it; the tip's own rules decide when it shows.
    func anchor(
        _ content: AnyView,
        tip id: FeatureTipID,
        arrowEdge: Edge
    ) -> AnyView
}

public extension EnvironmentValues {
    /// The platform's tips; set once at the app's root. `nil` (Android, previews) shows no tips.
    var featureTipAnchoring: (any FeatureTipAnchoring)? {
        get { self[FeatureTipAnchoringKey.self] }
        set { self[FeatureTipAnchoringKey.self] = newValue }
    }
}

// MARK: - Environment Key

private struct FeatureTipAnchoringKey: EnvironmentKey {
    static var defaultValue: (any FeatureTipAnchoring)? { nil }
}
