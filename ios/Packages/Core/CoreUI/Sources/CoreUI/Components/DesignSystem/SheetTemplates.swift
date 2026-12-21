import Assets
import SwiftUI

// MARK: - Confirmation sheet

/// A row in a confirmation sheet's details card ("Shared by · Alex", "Replaces data on this iPhone").
public struct ConfirmationDetail: Identifiable {
    public let id: String
    let systemImage: String
    let title: String
    let subtitle: String?
    let value: String?
    let isWarning: Bool

    public init(systemImage: String, title: String, subtitle: String? = nil, value: String? = nil, isWarning: Bool = false) {
        self.id = title
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.isWarning = isWarning
    }
}

/// A button in a confirmation sheet.
public struct ConfirmationAction {
    let title: String
    let role: PrimaryActionButton.Role
    let isEnabled: Bool
    let isLoading: Bool
    let accessibilityIdentifier: String?
    let handler: () -> Void

    public init(
        _ title: String,
        role: PrimaryActionButton.Role = .standard,
        isEnabled: Bool = true,
        isLoading: Bool = false,
        accessibilityIdentifier: String? = nil,
        handler: @escaping () -> Void
    ) {
        self.title = title
        self.role = role
        self.isEnabled = isEnabled
        self.isLoading = isLoading
        self.accessibilityIdentifier = accessibilityIdentifier
        self.handler = handler
    }
}

/// Template for decisions that need context.
///
/// A hero icon, a title, one line of explanation, a card with the facts or choices, a primary button and an
/// optional text button (Shared Access sheets, Delete Category). Present it as a sheet; the caller picks the
/// detents.
public struct ConfirmationSheet<Content: View>: View {
    public enum Tone {
        /// Accent-tinted hero: invitations, joins, switches.
        case standard
        /// Negative-tinted hero: deletes and replacements.
        case destructive
    }

    private let heroSystemImage: String
    private let tone: Tone
    private let title: String
    private let message: String
    private let closeLabel: String
    private let closeAccessibilityIdentifier: String?
    private let primary: ConfirmationAction?
    private let secondary: ConfirmationAction?
    private let onClose: () -> Void
    private let content: Content
    private let fitsContent: Bool
    @State private var contentHeight: CGFloat = 0

    /// - Parameter fitsContent: sizes the sheet to its content with a height detent, instead of the
    ///   caller choosing detents.
    public init(
        heroSystemImage: String,
        tone: Tone = .standard,
        title: String,
        message: String,
        closeLabel: String,
        closeAccessibilityIdentifier: String? = nil,
        primary: ConfirmationAction?,
        secondary: ConfirmationAction? = nil,
        fitsContent: Bool = false,
        onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.fitsContent = fitsContent
        self.heroSystemImage = heroSystemImage
        self.tone = tone
        self.title = title
        self.message = message
        self.closeLabel = closeLabel
        self.closeAccessibilityIdentifier = closeAccessibilityIdentifier
        self.primary = primary
        self.secondary = secondary
        self.onClose = onClose
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                hero
                VStack(spacing: Spacing.xs) {
                    Text(title)
                        .font(AppFonts.title1Emphasized)
                        .foregroundStyle(AppColors.Text.primary)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, Spacing.md)
                content
                    .cardBackground(.raised)
                VStack(spacing: Spacing.xs) {
                    if let primary {
                        PrimaryActionButton(
                            primary.title,
                            role: primary.role,
                            isEnabled: primary.isEnabled,
                            isLoading: primary.isLoading,
                            action: primary.handler
                        )
                        .accessibilityIdentifier(primary.accessibilityIdentifier ?? "")
                    }
                    if let secondary {
                        Button(action: secondary.handler) {
                            Text(secondary.title)
                                .font(AppFonts.headline)
                                .foregroundStyle(secondary.role == .destructive ? AppColors.Money.negative : AppColors.accent)
                                .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!secondary.isEnabled)
                        .accessibilityIdentifier(secondary.accessibilityIdentifier ?? "")
                    }
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.md)
            .padding(.bottom, Spacing.lg)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { contentHeight = proxy.size.height }
                        .onChange(of: proxy.size.height) { _, height in contentHeight = height }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .modifier(FittedDetentModifier(isEnabled: fitsContent, height: contentHeight))
        .overlay(alignment: .topLeading) {
            GlassIconButton(systemName: Icons.DesignSystem.close, accessibilityLabel: closeLabel, action: onClose)
                .accessibilityIdentifier(closeAccessibilityIdentifier ?? "")
                .padding(Spacing.md)
        }
        .background(AppColors.Background.sheet)
    }

    private var hero: some View {
        Image(systemName: heroSystemImage)
            .font(.title)
            .foregroundStyle(tone == .standard ? AppColors.accent : AppColors.Money.negative)
            .frame(width: ConfirmationSheetConstants.heroSize, height: ConfirmationSheetConstants.heroSize)
            .background(tone == .standard ? AppColors.accentSoft : AppColors.Background.surfaceRaised, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Outside the generic sheet: generic types can't have static stored properties.
private enum ConfirmationSheetConstants {
    static let heroSize: CGFloat = 64
    static let medium = PresentationDetent.medium
}

/// A height detent that follows the measured content, once it is known.
struct FittedDetentModifier: ViewModifier {
    let isEnabled: Bool
    let height: CGFloat

    func body(content: Content) -> some View {
        if isEnabled, height > 0 {
            content.presentationDetents([.height(height)])
        } else if isEnabled {
            content.presentationDetents([ConfirmationSheetConstants.medium])
        } else {
            content
        }
    }
}

public extension ConfirmationSheet where Content == ConfirmationDetailsList {
    /// A confirmation sheet whose card lists `details`.
    init(
        heroSystemImage: String,
        tone: Tone = .standard,
        title: String,
        message: String,
        details: [ConfirmationDetail],
        closeLabel: String,
        primary: ConfirmationAction,
        secondary: ConfirmationAction? = nil,
        fitsContent: Bool = false,
        onClose: @escaping () -> Void
    ) {
        self.init(
            heroSystemImage: heroSystemImage,
            tone: tone,
            title: title,
            message: message,
            closeLabel: closeLabel,
            primary: primary,
            secondary: secondary,
            fitsContent: fitsContent,
            onClose: onClose
        ) {
            ConfirmationDetailsList(details: details)
        }
    }
}

/// The default card content of a confirmation sheet.
public struct ConfirmationDetailsList: View {
    let details: [ConfirmationDetail]

    public init(details: [ConfirmationDetail]) {
        self.details = details
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(details.enumerated()), id: \.element.id) { index, detail in
                HStack(spacing: Spacing.sm) {
                    Image(systemName: detail.systemImage)
                        .font(.subheadline)
                        .foregroundStyle(detail.isWarning ? AppColors.Money.negative : AppColors.accent)
                        .frame(width: Constants.iconSize, height: Constants.iconSize)
                        .background(detail.isWarning ? AppColors.Background.sheet : AppColors.accentSoft, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Constants.textSpacing) {
                        Text(detail.title)
                            .font(AppFonts.body)
                            .foregroundStyle(AppColors.Text.primary)
                        if let subtitle = detail.subtitle {
                            Text(subtitle)
                                .font(AppFonts.footnote)
                                .foregroundStyle(AppColors.Text.secondary)
                        }
                    }
                    Spacer(minLength: Spacing.xs)
                    if let value = detail.value {
                        Text(value)
                            .font(AppFonts.body)
                            .foregroundStyle(AppColors.Text.secondary)
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
                .frame(minHeight: Size.touchTarget)
                .overlay(alignment: .bottom) {
                    if index < details.count - 1 {
                        AppColors.separator
                            .frame(height: Constants.separatorHeight)
                            .padding(.leading, Spacing.md + Constants.iconSize + Spacing.sm)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private enum Constants {
        static let iconSize: CGFloat = 30
        static let textSpacing: CGFloat = 2
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Picker sheet

/// Template for choosing something with a preview before confirming (icon picker, Receipt Total and Add Category amount sheets).
///
/// ✕ on the left, a title, a ✓ confirm button on the right, then a preview and the picker content.
public struct PickerSheet<Preview: View, Content: View>: View {
    private let title: String
    private let closeLabel: String
    private let confirmLabel: String
    private let isConfirmEnabled: Bool
    private let onClose: () -> Void
    private let onConfirm: () -> Void
    private let preview: Preview
    private let content: Content

    public init(
        title: String,
        closeLabel: String,
        confirmLabel: String,
        isConfirmEnabled: Bool = true,
        onClose: @escaping () -> Void,
        onConfirm: @escaping () -> Void,
        @ViewBuilder preview: () -> Preview,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.closeLabel = closeLabel
        self.confirmLabel = confirmLabel
        self.isConfirmEnabled = isConfirmEnabled
        self.onClose = onClose
        self.onConfirm = onConfirm
        self.preview = preview()
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: Spacing.md) {
            HStack {
                GlassIconButton(systemName: Icons.DesignSystem.close, accessibilityLabel: closeLabel, action: onClose)
                Spacer()
                ConfirmButton(accessibilityLabel: confirmLabel, isEnabled: isConfirmEnabled, action: onConfirm)
            }
            .overlay {
                Text(title)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.Text.primary)
                    .accessibilityAddTraits(.isHeader)
            }
            preview
            content
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.md)
        .background(AppColors.Background.sheet)
    }
}

#if !os(Android)
#Preview("Confirmation") {
    ConfirmationSheet(
        heroSystemImage: "person.2.fill",
        title: "Join “Family space”?",
        message: "Alex shared this space with you. Everyone edits the same data.",
        details: [
            .init(systemImage: "person.crop.circle", title: "Shared by", value: "Alex"),
            .init(systemImage: "exclamationmark.triangle.fill", title: "Replaces data on this iPhone", subtitle: "124 transactions, 6 accounts", isWarning: true),
        ],
        closeLabel: "Close",
        primary: .init("Join") {},
        secondary: .init("Back Up My Data First") {},
        onClose: {}
    )
}
#endif

#if !os(Android)
#Preview("Picker") {
    PickerSheet(
        title: "Choose Icon",
        closeLabel: "Close",
        confirmLabel: "Done",
        isConfirmEnabled: false,
        onClose: {},
        onConfirm: {}
    ) {
        MoneyRow(iconId: "salad", title: "Groceries", subtitle: "Food", amount: nil, kind: .expense, on: .raised)
            .cardBackground(.raised)
    } content: {
        Text("Content")
    }
}
#endif
