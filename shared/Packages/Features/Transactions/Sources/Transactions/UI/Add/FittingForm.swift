import SwiftUI

/// The form as it is, or in a `ScrollView` when it is taller than the screen allows (iPhone SE).
///
/// `ViewThatFits` measures, so no screen size is hard-coded. A few points of overflow (`tolerance`) don't scroll,
/// except on Android: SkipUI has no `Layout` to report a smaller size with.
struct FittingForm<Content: View>: View {
    // MARK: - Public Variables

    /// Whether the content is a list. Android doesn't measure one: Compose can't tell a lazy list's ideal height
    /// and crashes.
    let scrollsItself: Bool
    let tolerance: CGFloat
    @ViewBuilder let content: () -> Content

    // MARK: - UI Structure

    var body: some View {
        #if os(Android)
        if scrollsItself {
            content()
        } else {
            ViewThatFits(in: .vertical) {
                content()
                ScrollView { content() }
            }
        }
        #else
        ViewThatFits(in: .vertical) {
            FitTolerance(tolerance: tolerance) { content() }
            ScrollView { content() }
        }
        #endif
    }
}

#if !os(Android)
/// Wraps one view and tells `ViewThatFits` its ideal height is `tolerance` smaller than it is.
///
/// Content that overflows by a few points then still counts as fitting. The content is sized and laid
/// out as without the wrapper.
private struct FitTolerance: Layout {
    // MARK: - Public Variables

    let tolerance: CGFloat

    // MARK: - Public Methods

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let size = content.sizeThatFits(proposal)
        // A nil height asks for the ideal size, which is what `ViewThatFits` compares.
        guard proposal.height == nil else { return size }
        return CGSize(width: size.width, height: max(size.height - tolerance, 0))
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
#endif
