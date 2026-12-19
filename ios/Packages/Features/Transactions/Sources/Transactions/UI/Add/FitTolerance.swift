import SwiftUI

/// Wraps one view and tells `ViewThatFits` its ideal height is `tolerance` smaller than it is.
///
/// Content that overflows by a few points then still counts as fitting. The content is sized and laid
/// out as without the wrapper.
struct FitTolerance: Layout {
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
