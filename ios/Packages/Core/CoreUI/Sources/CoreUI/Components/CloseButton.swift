import Assets
import SwiftUI

/// Reusable close ("×") button used in navigation bars and overlays.
///
/// Renders the standard `Icons.AppUI.close` symbol in a 32×32 frame (growing with Dynamic Type) and a
/// localized "Close" accessibility label. The tint defaults to `AppColors.Text.primary`.
public struct CloseButton: View {
    // MARK: - Public Variables

    let action: () -> Void
    let tint: Color
    let accessibilityIdentifier: String?

    // MARK: - Constructors

    public init(
        action: @escaping () -> Void,
        tint: Color = AppColors.Text.primary,
        accessibilityIdentifier: String? = nil
    ) {
        self.action = action
        self.tint = tint
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    // MARK: - Public Methods

    public var body: some View {
        Button(action: action) {
            Image(icon: Icons.AppUI.close, weight: .bold)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundColor(tint)
                .frame(minWidth: Constants.glyphFrame, minHeight: Constants.glyphFrame)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Strings.Common.close)
        .modifier(OptionalAccessibilityIdentifier(identifier: accessibilityIdentifier))
    }

    // MARK: - Constants

    private enum Constants {
        /// The glyph's frame. Meant for toolbars, whose item button supplies the 44 pt tap target and the
        /// circular glass background; a 44 pt frame here stretches that background into a capsule.
        static let glyphFrame: CGFloat = 32
    }
}

private struct OptionalAccessibilityIdentifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier, !identifier.isEmpty {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}
