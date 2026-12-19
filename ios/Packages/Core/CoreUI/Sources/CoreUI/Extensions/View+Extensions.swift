import SwiftUI

extension View {
    public func actionHandler(_ handle: @escaping (any ViewAction) -> Void) -> some View {
        modifier(ActionHandlerModifier(handle: handle))
    }
}

extension View {
    public func navigationActionHandler(_ path: Binding<NavigationPath>) -> some View {
        modifier(NavigationActionHandlerModifier(path: path))
    }
}

// MARK: - Private modifiers

private struct ActionHandlerModifier: ViewModifier {
    @Environment(\.viewActionAnalyticsHandler) private var analyticsHook

    let handle: (any ViewAction) -> Void

    func body(content: Content) -> some View {
        content.environment(\.actionHandler, DefaultActionHandler { action in
            analyticsHook(action)
            handle(action)
        })
    }
}

private struct NavigationActionHandlerModifier: ViewModifier {
    @Environment(\.viewActionAnalyticsHandler) private var analyticsHook

    let path: Binding<NavigationPath>

    func body(content: Content) -> some View {
        content.environment(\.actionHandler, DefaultActionHandler { action in
            analyticsHook(action)
            path.wrappedValue.append(action)
        })
    }
}
