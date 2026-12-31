import SwiftUI

/// Rows without spacing for a card inside a scroll view, built only as they scroll into view.
///
/// On Android all rows are built at once: SkipUI gives a lazy stack inside a scroll view a height of its own instead
/// of its rows' height.
public struct LazyRows<Content: View>: View {
    // MARK: - Constructors

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    // MARK: - UI Structure

    public var body: some View {
        #if os(Android)
        VStack(spacing: 0) { content }
        #else
        LazyVStack(spacing: 0) { content }
        #endif
    }

    // MARK: - Private Variables

    private let content: Content
}
