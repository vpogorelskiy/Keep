import Analytics
import SwiftUI

extension View {
    /// Reports that the sheet with this content closed, whichever way: by a button, a swipe or the app itself.
    func trackSheetDismissal(_ screen: AnalyticsScreen) -> some View {
        modifier(TrackSheetDismissalModifier(screen: screen))
    }
}

struct TrackSheetDismissalModifier: ViewModifier {
    // MARK: - Public Variables

    let screen: AnalyticsScreen

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content.onDisappear { analytics.track(.sheetDismissed(screen: screen)) }
    }

    // MARK: - Private Variables

    @Environment(\.analyticsService) private var analytics
}
