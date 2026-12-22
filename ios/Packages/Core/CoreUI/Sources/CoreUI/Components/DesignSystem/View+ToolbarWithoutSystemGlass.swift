import SwiftUI

public extension View {
    /// A toolbar whose items bring their own background (`ConfirmButton`, `ToolbarButtonGroup`).
    ///
    /// Stops iOS 26 from drawing its own glass behind them, which would show a double outline.
    ///
    /// The availability check sits on the view, not inside the toolbar content: `if #available` in a
    /// `ToolbarContentBuilder` needs a SwiftUI symbol that optimized builds (Beta, Release) can't link.
    @ViewBuilder
    func toolbarWithoutSystemGlass<Content: ToolbarContent>(
        @ToolbarContentBuilder content: () -> Content
    ) -> some View {
        #if os(Android)
        toolbar { content() }
        #else
        if #available(iOS 26, *) {
            toolbar { content().sharedBackgroundVisibility(.hidden) }
        } else {
            toolbar { content() }
        }
        #endif
    }
}
