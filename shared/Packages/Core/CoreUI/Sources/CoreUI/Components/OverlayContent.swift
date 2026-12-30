import SwiftUI

/// Carries a view up to the container that draws it above the content.
public struct OverlayContentPreferenceKey: PreferenceKey {
    public static let defaultValue: AnyView? = nil
    public static func reduce(value: inout AnyView?, nextValue: () -> AnyView?) {
        if let next = nextValue() {
            value = next
        }
    }
}

public extension View {
    /// Draws `content` over the whole ``BaseNavigationScreen`` this view is in.
    ///
    /// On Android it covers this view only, not the navigation bar: SkipUI can't draw a preference's value.
    func overlayContent<V: View>(@ViewBuilder _ content: () -> V?) -> some View {
        #if os(Android)
        overlay(alignment: .bottom) { content() }
        #else
        preference(
            key: OverlayContentPreferenceKey.self,
            value: content().map { AnyView($0) }
        )
        #endif
    }
}
