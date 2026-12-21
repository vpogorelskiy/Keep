import Assets
import SwiftUI

/// Capsule chip used for filters and tags.
public struct ChipButton: View {
    public enum Kind {
        /// Search filters. Shows a chevron when it opens a menu.
        case filter
        /// Transaction tags; the leading "tag" chip has only an icon and is touch-target wide, so it
        /// lines up with a `CircleIconButton` above it.
        case tag
    }

    private let title: String?
    private let systemImage: String?
    private let kind: Kind
    private let isSelected: Bool
    private let showsMenuIndicator: Bool
    private let level: CardLevel
    private let accessibilityLabel: String?
    private let action: () -> Void

    public init(
        _ title: String? = nil,
        systemImage: String? = nil,
        kind: Kind = .filter,
        isSelected: Bool = false,
        showsMenuIndicator: Bool = false,
        on level: CardLevel = .surface,
        accessibilityLabel: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.kind = kind
        self.isSelected = isSelected
        self.showsMenuIndicator = showsMenuIndicator
        self.level = level
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xxs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.footnote.weight(.semibold))
                }
                if let title {
                    Text(title)
                        .font(AppFonts.control)
                        .lineLimit(1)
                }
                if showsMenuIndicator {
                    Image(systemName: Icons.DesignSystem.chevronDown)
                        .font(.caption2.weight(.semibold))
                }
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, title == nil ? 0 : Spacing.sm)
            .frame(minWidth: title == nil ? Size.touchTarget : Constants.height, minHeight: Constants.height)
            .background(background, in: Capsule())
            // Taps register over the full touch-target height; the layout stays at the chip's height.
            .padding(.vertical, Constants.hitSlop)
            .contentShape(Rectangle())
            .padding(.vertical, -Constants.hitSlop)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var foreground: Color {
        isSelected ? AppColors.accent : AppColors.Text.primary
    }

    private var background: Color {
        isSelected ? AppColors.accentSoft : level.color
    }

    private enum Constants {
        static let height: CGFloat = 34
        static let hitSlop: CGFloat = (Size.touchTarget - height) / 2
    }
}

#if !os(Android)
#Preview {
    HStack {
        ChipButton("October 2026", isSelected: true) {}
        ChipButton("Account", showsMenuIndicator: true) {}
        ChipButton(systemImage: "tag", kind: .tag, accessibilityLabel: "Tags") {}
        ChipButton("groceries", kind: .tag, isSelected: true) {}
    }
    .padding()
    .background(AppColors.Background.grouped)
}
#endif
