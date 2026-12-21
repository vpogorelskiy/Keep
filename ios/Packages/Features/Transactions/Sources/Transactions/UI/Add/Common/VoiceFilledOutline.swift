import CoreUI
import SwiftUI

// Guarded because the Skip plugin ignores the manifest's `exclude` and rejects a private view modifier.
#if !os(Android)
/// The accent outline on a field voice filled in. Fades with its `isVisible` change.
private struct VoiceFilledOutline<S: InsettableShape>: ViewModifier {
    // MARK: - Constructors

    init(
        isVisible: Bool,
        shape: S,
        inset: CGFloat
    ) {
        self.isVisible = isVisible
        self.shape = shape
        self.inset = inset
    }

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content.overlay {
            shape
                .strokeBorder(AppColors.accent, lineWidth: VoiceFilledOutlineConstants.lineWidth)
                .padding(inset)
                .opacity(isVisible ? 1 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Private Variables

    private let isVisible: Bool
    private let shape: S
    private let inset: CGFloat
}

/// Outside the generic type, which can't hold static stored properties.
private enum VoiceFilledOutlineConstants {
    static let lineWidth: CGFloat = 1.5
}

extension View {
    func voiceFilledOutline<S: InsettableShape>(
        _ isVisible: Bool,
        shape: S,
        inset: CGFloat = 0
    ) -> some View {
        modifier(VoiceFilledOutline(isVisible: isVisible, shape: shape, inset: inset))
    }
}
#endif
