#if canImport(SwiftUI)
import SwiftUI

// MARK: - Environment key

private struct AnalyticsServiceKey: EnvironmentKey {
    static let defaultValue: any AnalyticsService = NoOpAnalyticsService()
}

extension EnvironmentValues {
    public var analyticsService: any AnalyticsService {
        get { self[AnalyticsServiceKey.self] }
        set { self[AnalyticsServiceKey.self] = newValue }
    }
}

// MARK: - trackScreen modifier

private struct TrackScreenModifier: ViewModifier {
    @Environment(\.analyticsService) private var analytics
    let screen: AnalyticsScreen

    func body(content: Content) -> some View {
        content.onAppear {
            analytics.track(.screenView(screen))
        }
    }
}

extension View {
    public func trackScreen(_ screen: AnalyticsScreen) -> some View {
        modifier(TrackScreenModifier(screen: screen))
    }
}
#endif
