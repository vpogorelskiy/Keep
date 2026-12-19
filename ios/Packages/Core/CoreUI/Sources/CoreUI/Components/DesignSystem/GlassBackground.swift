import SwiftUI

public extension View {
    /// Liquid Glass background for floating chrome (toolbar buttons, bottom search bar).
    ///
    /// Uses `.glassEffect` on iOS 26+, a material with a soft shadow on earlier versions, and a solid
    /// raised surface when Reduce Transparency is on. Content (lists, cards) never uses glass.
    func glassBackground<S: Shape>(in shape: S) -> some View {
        modifier(GlassBackgroundModifier(shape: shape))
    }
}

private struct GlassBackgroundModifier<S: Shape>: ViewModifier {
    let shape: S

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(AppColors.Background.surfaceRaised, in: shape)
        } else if #available(iOS 26, *) {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .shadow(color: .black.opacity(GlassConstants.shadowOpacity), radius: GlassConstants.shadowRadius, y: GlassConstants.shadowOffsetY)
        }
    }
}

/// Outside the generic modifier: generic types can't have static stored properties.
private enum GlassConstants {
    static let shadowOpacity: Double = 0.08
    static let shadowRadius: CGFloat = 5
    static let shadowOffsetY: CGFloat = 2
}
