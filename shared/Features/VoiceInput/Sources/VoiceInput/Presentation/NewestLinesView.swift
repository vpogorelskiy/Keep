import CoreUI
import SwiftUI

/// Text that grows at its end, in a fixed height: the newest lines stay in view once there are more than fit.
///
/// On Android older lines can't be scrolled back to: SkipUI has no `defaultScrollAnchor`, so the text is pinned to
/// the bottom and cut off at the top.
struct NewestLinesView<Content: View>: View {
    // MARK: - Constructors

    init(
        height: CGFloat,
        @ViewBuilder content: () -> Content
    ) {
        self.height = height
        self.content = content()
    }

    // MARK: - UI Structure

    var body: some View {
        #if os(Android)
        content
            .frame(height: height, alignment: .bottomLeading)
            .clipped()
        #else
        ScrollView {
            content
        }
        .defaultScrollAnchor(.bottom)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: height)
        #endif
    }

    // MARK: - Private Variables

    private let height: CGFloat
    private let content: Content
}
