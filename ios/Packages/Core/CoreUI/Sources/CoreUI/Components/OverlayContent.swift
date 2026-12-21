#if !os(Android)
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
    func overlayContent<V: View>(@ViewBuilder _ content: () -> V?) -> some View {
        preference(
            key: OverlayContentPreferenceKey.self,
            value: content().map { AnyView($0) }
        )
    }
}
#endif
