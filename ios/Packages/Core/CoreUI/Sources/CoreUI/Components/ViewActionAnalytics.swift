import SwiftUI

/// The environment key of the closure that reports a ``ViewAction`` to analytics.
public struct ViewActionAnalyticsHandlerKey: EnvironmentKey {
    public static let defaultValue: (any ViewAction) -> Void = { _ in }
}

extension EnvironmentValues {
    public var viewActionAnalyticsHandler: (any ViewAction) -> Void {
        get { self[ViewActionAnalyticsHandlerKey.self] }
        set { self[ViewActionAnalyticsHandlerKey.self] = newValue }
    }
}

extension View {
    public func viewActionAnalyticsHandler(_ handler: @escaping (any ViewAction) -> Void) -> some View {
        self.environment(\.viewActionAnalyticsHandler, handler)
    }
}
