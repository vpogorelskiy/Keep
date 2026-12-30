import SwiftUI

// 1. Define your action protocol
/// An action a screen reports to its router, such as opening a picker or a form.
public protocol ViewAction: Hashable, Identifiable {
}

/// Handles the ``ViewAction``s of the screens below it in the view hierarchy.
public protocol ActionHandler {
    func handle(_ : any ViewAction)
}

// 2. Create an action handler in the environment
/// An ``ActionHandler`` that forwards each action to a closure.
public struct DefaultActionHandler: ActionHandler {
    
    
    public init(handle: @escaping (any ViewAction) -> Void) {
        self._handle = handle
    }
    
    public func handle(_ action: any ViewAction) {
        _handle(action)
    }
    
    private let _handle: (any ViewAction) -> Void
}

/// The environment key of ``ActionHandler``; the default ignores every action.
public struct ActionHandlerKey: EnvironmentKey {
    public static let defaultValue: ActionHandler = DefaultActionHandler { _ in }
}

extension EnvironmentValues {
    public var actionHandler: ActionHandler {
        get { self[ActionHandlerKey.self] }
        set { self[ActionHandlerKey.self] = newValue }
    }
}
