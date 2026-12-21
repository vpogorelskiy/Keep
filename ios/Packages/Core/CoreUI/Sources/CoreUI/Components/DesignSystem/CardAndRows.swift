import Assets
import Icons
import SwiftUI

// MARK: - Card background

/// Which surface a card sits on.
public enum CardLevel {
    /// A card on a grouped screen background (tabs, pushed screens).
    case surface
    /// A card inside a sheet; uses the raised surface so it stays visible in Dark.
    case raised

    var color: Color {
        switch self {
        case .surface: AppColors.Background.surface
        case .raised: AppColors.Background.surfaceRaised
        }
    }
}

public extension View {
    /// Card surface with the card radius and no stroke; separation comes from the surface color.
    func cardBackground(_ level: CardLevel = .surface) -> some View {
        background(level.color, in: RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
    }
}

// MARK: - Form row

/// A 44pt row inside a card: optional icon, label, optional value (with an optional catalogue icon
/// before it, e.g. the chosen account or category) and an accessory. Used by Settings, forms and
/// details cards.
public struct FormRow: View {
    public enum Accessory {
        case none
        case chevron
        /// An SF Symbol instead of a chevron.
        case systemImage(String)
        /// An `↗` for rows that open a web page outside the app.
        case external
        /// An accent checkmark on the selected option of a single-choice list.
        case checkmark
    }

    private let title: String
    private let value: String?
    private let valueIconId: String?
    private let icon: Image?
    private let titleColor: Color
    private let valueColor: Color
    private let accessory: Accessory
    private let showsSeparator: Bool

    /// - Parameters:
    ///   - valueIconId: a catalogue icon (user data, `CatalogOrSystemIcon`) shown before the value;
    ///     nothing when nil or when there is no value.
    ///   - valueColor: the value's color; tertiary for a disabled row (with a tertiary `titleColor`).
    public init(
        _ title: String,
        value: String? = nil,
        valueIconId: String? = nil,
        systemImage: String? = nil,
        titleColor: Color = AppColors.Text.primary,
        valueColor: Color = AppColors.Text.secondary,
        accessory: Accessory = .chevron,
        showsSeparator: Bool = false
    ) {
        self.title = title
        self.value = value
        self.valueIconId = valueIconId
        self.icon = systemImage.map { Image(systemName: $0) }
        self.titleColor = titleColor
        self.valueColor = valueColor
        self.accessory = accessory
        self.showsSeparator = showsSeparator
    }

    /// For an icon that isn't an SF Symbol, e.g. `Image(customSymbol:)`.
    public init(
        _ title: String,
        value: String? = nil,
        image: Image,
        titleColor: Color = AppColors.Text.primary,
        accessory: Accessory = .chevron,
        showsSeparator: Bool = false
    ) {
        self.title = title
        self.value = value
        self.valueIconId = nil
        self.icon = image
        self.titleColor = titleColor
        self.valueColor = AppColors.Text.secondary
        self.accessory = accessory
        self.showsSeparator = showsSeparator
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            if let icon {
                icon
                    .font(.subheadline)
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Constants.iconSize, height: Constants.iconSize)
                    .background(AppColors.accentSoft, in: Circle())
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(AppFonts.body)
                .foregroundStyle(titleColor)
            Spacer(minLength: Spacing.xs)
            if let value {
                HStack(spacing: Spacing.xs) {
                    if let valueIconId {
                        CatalogOrSystemIcon(iconId: valueIconId)
                            .frame(width: Constants.valueIconSize, height: Constants.valueIconSize)
                            .accessibilityHidden(true)
                    }
                    Text(value)
                        .font(AppFonts.body)
                        .foregroundStyle(valueColor)
                        .lineLimit(1)
                }
            }
            accessoryView
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, separatorInset)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var accessoryView: some View {
        switch accessory {
        case .none:
            EmptyView()
        case .chevron:
            Image(systemName: Icons.DesignSystem.chevronRight)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        case .systemImage(let name):
            Image(systemName: name)
                .font(.footnote)
                .foregroundStyle(AppColors.Text.secondary)
        case .external:
            Image(systemName: Icons.DesignSystem.externalLink)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        case .checkmark:
            // VoiceOver hears "Selected" from the row's `.isSelected` trait instead.
            Image(systemName: Icons.DesignSystem.confirm)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColors.accent)
                .accessibilityHidden(true)
        }
    }

    private var separatorInset: CGFloat {
        icon == nil ? Spacing.md : Spacing.md + Constants.iconSize + Spacing.sm
    }

    private enum Constants {
        static let iconSize: CGFloat = 30
        static let valueIconSize: CGFloat = 24
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Form toggle row

/// A 44pt row inside a card with a switch: icon, label and a `Toggle` (Settings › Privacy › App lock).
///
/// Lays out like `FormRow`; the whole row is one switch for VoiceOver.
public struct FormToggleRow: View {
    // MARK: - Constructors

    public init(
        _ title: String,
        systemImage: String,
        isOn: Binding<Bool>,
        showsSeparator: Bool = false
    ) {
        self.title = title
        self.systemImage = systemImage
        self._isOn = isOn
        self.showsSeparator = showsSeparator
    }

    // MARK: - UI Structure

    public var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: systemImage)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Constants.iconSize, height: Constants.iconSize)
                    .background(AppColors.accentSoft, in: Circle())
                    .accessibilityHidden(true)
                Text(title)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
            }
        }
        .tint(AppColors.accent)
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, Spacing.md + Constants.iconSize + Spacing.sm)
            }
        }
    }

    // MARK: - Private Variables

    @Binding private var isOn: Bool
    private let title: String
    private let systemImage: String
    private let showsSeparator: Bool

    // MARK: - Constants

    private enum Constants {
        static let iconSize: CGFloat = 30
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Section header

/// Uppercase footnote title above a card, with an optional trailing value
/// (a day subtotal, "$95.40 of $120.00") or a trailing accent button ("All favorites").
public struct SectionHeader: View {
    /// A trailing button in the header.
    public struct Action {
        let title: String
        let accessibilityIdentifier: String?
        let handler: () -> Void

        public init(
            _ title: String,
            accessibilityIdentifier: String? = nil,
            handler: @escaping () -> Void
        ) {
            self.title = title
            self.accessibilityIdentifier = accessibilityIdentifier
            self.handler = handler
        }
    }

    private let title: String
    private let trailing: String?
    private let trailingColor: Color
    private let action: Action?

    public init(_ title: String, trailing: String? = nil, trailingColor: Color = AppColors.Text.secondary) {
        self.title = title
        self.trailing = trailing
        self.trailingColor = trailingColor
        self.action = nil
    }

    public init(
        _ title: String,
        action: Action
    ) {
        self.title = title
        self.trailing = nil
        self.trailingColor = AppColors.accent
        self.action = action
    }

    public var body: some View {
        HStack {
            Text(title)
                .textCase(.uppercase)
                .foregroundStyle(AppColors.Text.secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                Button(action.title, action: action.handler)
                    .buttonStyle(.plain)
                    .foregroundStyle(trailingColor)
                    .frame(minHeight: Size.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(action.accessibilityIdentifier ?? action.title)
                    // The 44pt tap area must not push the card below further down than a plain header.
                    .padding(.vertical, -(Size.touchTarget - Constants.textHeight) / 2)
            } else if let trailing {
                Text(trailing)
                    .monospacedDigit()
                    .foregroundStyle(trailingColor)
            }
        }
        .font(AppFonts.footnoteEmphasized)
        .padding(.horizontal, Spacing.md)
    }

    private enum Constants {
        static let textHeight: CGFloat = 16
    }
}

#if !os(Android)
#Preview {
    VStack(alignment: .leading, spacing: Spacing.xs) {
        SectionHeader("Manage")
        VStack(spacing: 0) {
            FormRow("Categories", value: "14", systemImage: "folder", showsSeparator: true)
            FormRow("Shared access", systemImage: "person.2.fill", accessory: .systemImage("lock.fill"))
        }
        .cardBackground()
        SectionHeader("Today", trailing: "−$22.00")
    }
    .padding()
    .background(AppColors.Background.grouped)
}
#endif
