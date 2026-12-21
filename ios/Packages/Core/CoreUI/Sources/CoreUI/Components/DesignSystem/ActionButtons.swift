import Assets
import SwiftUI

// MARK: - Primary action button

/// Full-width capsule button for the main action of a screen or sheet ("Save", "Join").
public struct PrimaryActionButton: View {
    public enum Role {
        /// Accent fill.
        case standard
        /// Raised surface with a negative-colored label ("Delete Category", "Replace with Copy").
        case destructive
        /// Raised surface with a primary label, next to an accent button (Cancel in the voice sheet).
        case neutral
    }

    private let title: String
    private let systemImage: String?
    private let role: Role
    private let isEnabled: Bool
    private let isLoading: Bool
    private let action: () -> Void

    /// - Parameter systemImage: An optional SF Symbol before the title ("Unlock with Face ID").
    public init(
        _ title: String,
        systemImage: String? = nil,
        role: Role = .standard,
        isEnabled: Bool = true,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.isEnabled = isEnabled
        self.isLoading = isLoading
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                if isLoading {
                    ProgressView().tint(foreground)
                } else if let systemImage {
                    Label(title, systemImage: systemImage).font(AppFonts.headline)
                } else {
                    Text(title).font(AppFonts.headline)
                }
            }
            .frame(maxWidth: .infinity, minHeight: Size.button)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isLoading)
        .opacity(isEnabled ? 1 : Constants.disabledOpacity)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isLoading ? .updatesFrequently : [])
    }

    private var foreground: Color {
        switch role {
        case .standard: AppColors.onAccent
        case .destructive: AppColors.Money.negative
        case .neutral: AppColors.Text.primary
        }
    }

    private var background: Color {
        role == .standard ? AppColors.accent : AppColors.Background.surfaceRaised
    }

    private enum Constants {
        static let disabledOpacity: Double = 0.4
    }
}

// MARK: - Glass icon button

/// A round glass button for floating controls over content (gear, back, close, search).
///
/// Inside a `.toolbar`, use a plain `Button` instead: the system toolbar already draws the
/// glass, and this button would add a second outline.
public struct GlassIconButton: View {
    private let systemName: String
    private let accessibilityLabel: String
    private let action: () -> Void

    public init(systemName: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.systemName = systemName
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColors.Text.primary)
                .frame(width: Size.touchTarget, height: Size.touchTarget)
                .glassBackground(in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Circle icon button

/// A round button on a surface, next to a field rather than in a toolbar (split, next to the category
/// button on Add Transaction).
public struct CircleIconButton: View {
    private let image: Image
    private let accessibilityLabel: String
    private let level: CardLevel
    private let tint: Color
    private let action: () -> Void

    /// - Parameter tint: the symbol's color; `AppColors.Money.negative` for a destructive action.
    public init(
        systemName: String,
        accessibilityLabel: String,
        on level: CardLevel = .surface,
        tint: Color = AppColors.Text.primary,
        action: @escaping () -> Void
    ) {
        self.init(image: Image(systemName: systemName), accessibilityLabel: accessibilityLabel, on: level, tint: tint, action: action)
    }

    /// For custom symbols: `CircleIconButton(image: Image(customSymbol: Icons.Transactions.split), …)`.
    public init(
        image: Image,
        accessibilityLabel: String,
        on level: CardLevel = .surface,
        tint: Color = AppColors.Text.primary,
        action: @escaping () -> Void
    ) {
        self.image = image
        self.accessibilityLabel = accessibilityLabel
        self.level = level
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            image
                .font(.body)
                .foregroundStyle(tint)
                .frame(width: Size.touchTarget, height: Size.touchTarget)
                .background(level.color, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Glass text button

/// Capsule glass button with a short label ("Edit", "Today").
public struct GlassTextButton: View {
    private let title: String
    private let action: () -> Void

    public init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
                .padding(.horizontal, Spacing.md)
                .frame(minHeight: Size.touchTarget)
                .glassBackground(in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Toolbar button group

/// Several related toolbar actions in one glass capsule (Categories: Add + Reorder).
///
/// Declare its toolbar with `.toolbarWithoutSystemGlass { … }` instead of `.toolbar`: the capsule is the
/// item's only background.
public struct ToolbarButtonGroup: View {
    public struct Item: Identifiable {
        public let id: String
        let systemName: String
        let accessibilityLabel: String
        let accessibilityIdentifier: String?
        let action: () -> Void

        public init(
            systemName: String,
            accessibilityLabel: String,
            accessibilityIdentifier: String? = nil,
            action: @escaping () -> Void
        ) {
            self.id = systemName
            self.systemName = systemName
            self.accessibilityLabel = accessibilityLabel
            self.accessibilityIdentifier = accessibilityIdentifier
            self.action = action
        }
    }

    private let items: [Item]

    public init(_ items: [Item]) {
        self.items = items
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                Button(action: item.action) {
                    Image(systemName: item.systemName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColors.Text.primary)
                        .frame(width: Size.touchTarget, height: Size.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.accessibilityLabel)
                .accessibilityIdentifier(item.accessibilityIdentifier ?? "")
            }
        }
        .padding(.horizontal, Spacing.xxs)
        .glassBackground(in: Capsule())
    }
}

// MARK: - Confirm button

/// ✓ on an accent circle: confirms a sheet or ends a mode (Reorder done, Save in forms and pickers).
///
/// In a toolbar, declare it with `.toolbarWithoutSystemGlass { … }` instead of `.toolbar`.
public struct ConfirmButton: View {
    private let accessibilityLabel: String
    private let isEnabled: Bool
    private let action: () -> Void

    public init(accessibilityLabel: String, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.accessibilityLabel = accessibilityLabel
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: Icons.DesignSystem.confirm)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColors.onAccent)
                .frame(width: Size.touchTarget, height: Size.touchTarget)
                .background(AppColors.accent, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : Constants.disabledOpacity)
        .accessibilityLabel(accessibilityLabel)
    }

    private enum Constants {
        static let disabledOpacity: Double = 0.35
    }
}

#if !os(Android)
#Preview {
    VStack(spacing: Spacing.md) {
        PrimaryActionButton("Save Expense") {}
        PrimaryActionButton("Delete Category", role: .destructive) {}
        PrimaryActionButton("Save", isEnabled: false) {}
        HStack {
            GlassIconButton(systemName: "gearshape", accessibilityLabel: "Settings") {}
            GlassTextButton("Edit") {}
            ToolbarButtonGroup([
                .init(systemName: "plus", accessibilityLabel: "Add") {},
                .init(systemName: "arrow.up.arrow.down", accessibilityLabel: "Reorder") {},
            ])
            ConfirmButton(accessibilityLabel: "Done") {}
        }
    }
    .padding()
    .background(AppColors.Background.sheet)
}
#endif
