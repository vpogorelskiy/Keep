#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import SwiftUI

/// Tells the tab container that a tab's content hid the tab bar.
///
/// So it can hide the chrome it draws over the bar too (the "+" hit area in `MainTabView`).
///
/// The owner injects one instance through `\.tabBarVisibility`; content uses `.tabBarHidden(_:)`
/// rather than setting `isHidden` directly.
public final class TabBarVisibility: ObservableObject {
    // MARK: - Public Variables

    @Published public private(set) var isHidden = false

    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func setHidden(_ hidden: Bool) {
        guard isHidden != hidden else { return }
        isHidden = hidden
    }
}

private struct TabBarVisibilityKey: EnvironmentKey {
    static let defaultValue = TabBarVisibility()
}

extension EnvironmentValues {
    /// Shared with the tab container that owns the tab bar.
    public var tabBarVisibility: TabBarVisibility {
        get { self[TabBarVisibilityKey.self] }
        set { self[TabBarVisibilityKey.self] = newValue }
    }
}

public extension View {
    /// Hides the system tab bar and reports it through `\.tabBarVisibility`. The bar comes back
    /// when `hidden` turns false or the view disappears.
    func tabBarHidden(_ hidden: Bool) -> some View {
        modifier(TabBarHiddenModifier(hidden: hidden))
    }
}

struct TabBarHiddenModifier: ViewModifier {
    let hidden: Bool

    @Environment(\.tabBarVisibility) private var visibility

    func body(content: Content) -> some View {
        content
            .toolbar(hidden ? .hidden : .visible, for: .tabBar)
            .onAppear { visibility.setHidden(hidden) }
            .onChange(of: hidden) { _, newValue in visibility.setHidden(newValue) }
            .onDisappear { visibility.setHidden(false) }
    }
}
