import Assets
import SwiftUI

// MARK: - Money row

/// A list row with a category icon, title, optional subtitle and an optional amount.
///
/// Used for transactions, accounts, favorites in list mode, split rows, and (without an amount)
/// picker rows such as the account type picker.
public struct MoneyRow: View {
    /// What the row shows on its trailing edge.
    public enum Trailing {
        /// An amount formatted without a sign; `MoneyKind` adds sign and color.
        case amount(String)
        /// Secondary text in the amount's place ("Any amount" for favorites without a fixed amount).
        case placeholder(String)
    }

    /// A small SF Symbol on one of the row's lines, sized to that line's font.
    ///
    /// Before the subtitle it says where a row comes from (↻ for a recurring draft, a mic for Siri); after
    /// the title it marks the row (a star on the default account).
    public struct Glyph: Equatable {
        public let systemName: String
        /// What VoiceOver reads for the glyph ("Repeats", "From Siri", "Default account").
        public let accessibilityLabel: String
        /// The glyph's color; `nil` takes the color of the line it sits on.
        public let tint: Color?

        public init(
            systemName: String,
            accessibilityLabel: String,
            tint: Color? = nil
        ) {
            self.systemName = systemName
            self.accessibilityLabel = accessibilityLabel
            self.tint = tint
        }
    }

    // MARK: - Constructors

    /// - Parameters:
    ///   - titleGlyph: a symbol right after the title, in the title's font; the title truncates before it,
    ///     so it always stays visible.
    ///   - subtitleGlyph: a symbol before the subtitle; shown only with a subtitle.
    ///   - subtitleLineLimit: the subtitle's maximum lines (truncated after them); `nil` wraps it as far
    ///     as it needs, for lists whose subtitle mustn't lose its end next to a wide amount.
    ///   - trailing: the amount or placeholder on the right; `nil` shows nothing.
    ///   - isMuted: a row for something no longer active (an ended recurring rule): title and amount
    ///     in the secondary text color (still readable, unlike a dimmed row) and the icon dimmed.
    public init(
        iconId: String,
        title: String,
        titleGlyph: Glyph? = nil,
        subtitle: String? = nil,
        subtitleGlyph: Glyph? = nil,
        subtitleLineLimit: Int? = 1,
        trailing: Trailing?,
        kind: MoneyKind? = nil,
        on level: CardLevel = .surface,
        iconTint: Color = AppColors.Text.secondary,
        showsSeparator: Bool = false,
        isMuted: Bool = false
    ) {
        self.iconId = iconId
        self.iconTint = iconTint
        self.isMuted = isMuted
        self.title = title
        self.titleGlyph = titleGlyph
        self.subtitle = subtitle
        self.subtitleGlyph = subtitleGlyph
        self.subtitleLineLimit = subtitleLineLimit
        self.trailing = trailing
        self.kind = kind
        self.level = level
        self.showsSeparator = showsSeparator
    }

    /// - Parameters:
    ///   - amount: formatted without a sign; `kind` adds sign and color. `nil` hides it.
    ///   - kind: how the amount is shown. Leave it out for a row without an amount; an amount
    ///     without a kind shows unsigned in the primary color.
    ///   - iconTint: the color of a symbol icon; catalogue images keep their colors.
    public init(
        iconId: String,
        title: String,
        subtitle: String? = nil,
        amount: String? = nil,
        kind: MoneyKind? = nil,
        on level: CardLevel = .surface,
        iconTint: Color = AppColors.Text.secondary,
        showsSeparator: Bool = false
    ) {
        self.init(
            iconId: iconId,
            title: title,
            subtitle: subtitle,
            trailing: amount.map(Trailing.amount),
            kind: kind,
            on: level,
            iconTint: iconTint,
            showsSeparator: showsSeparator
        )
    }

    // MARK: - UI Structure

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            CategoryIconView(iconId: iconId, on: level, tint: iconTint)
                .opacity(isMuted ? Constants.mutedIconOpacity : 1)
            VStack(alignment: .leading, spacing: Constants.titleSpacing) {
                HStack(spacing: Spacing.xxs) {
                    Text(title)
                        .lineLimit(1)
                    if let titleGlyph {
                        glyphImage(titleGlyph)
                            // Never squeezed: the title truncates first.
                            .fixedSize()
                    }
                }
                .font(AppFonts.body)
                .foregroundStyle(isMuted ? AppColors.Text.secondary : AppColors.Text.primary)
                if let subtitle {
                    HStack(spacing: Spacing.xxs) {
                        if let subtitleGlyph {
                            glyphImage(subtitleGlyph)
                                .font(AppFonts.caption)
                        }
                        Text(subtitle)
                            .font(AppFonts.footnote)
                            .lineLimit(subtitleLineLimit)
                            .fixedSize(horizontal: false, vertical: subtitleLineLimit != 1)
                    }
                    .foregroundStyle(AppColors.Text.secondary)
                }
            }
            // A wrapped subtitle can outgrow the row's minimum height: keep it off the separators.
            .padding(.vertical, subtitleLineLimit == 1 ? 0 : Spacing.xxs)
            Spacer(minLength: Spacing.xs)
            switch trailing {
            case .amount(let amount) where isMuted:
                // Sign kept (income/expense don't differ by color alone), color muted.
                Text(MoneyFormatting.signedText(amount, kind: kind ?? .balance(isNegative: false)))
                    .font(AppFonts.amountRow)
                    .foregroundStyle(AppColors.Text.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(Constants.amountMinimumScale)
            case .amount(let amount):
                AmountText(amount, kind: kind ?? .balance(isNegative: false))
            case .placeholder(let text):
                Text(text)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.secondary)
                    .lineLimit(1)
            case nil:
                EmptyView()
            }
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.row)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, Spacing.md + Size.iconContainer + Spacing.sm)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Private Variables

    private let iconId: String
    private let title: String
    private let titleGlyph: Glyph?
    private let subtitle: String?
    private let subtitleGlyph: Glyph?
    private let subtitleLineLimit: Int?
    private let trailing: Trailing?
    private let kind: MoneyKind?
    private let level: CardLevel
    private let iconTint: Color
    private let showsSeparator: Bool
    private let isMuted: Bool

    // MARK: - Constants

    private enum Constants {
        static let titleSpacing: CGFloat = 2
        static let separatorHeight: CGFloat = 1
        /// A muted row's icon; its text uses the secondary color instead.
        static let mutedIconOpacity: Double = 0.5
        static let amountMinimumScale: CGFloat = 0.6
    }
}

// MARK: - Private Methods

private extension MoneyRow {
    /// The glyph's symbol, in its own tint or (without one) the line's color.
    @ViewBuilder
    func glyphImage(_ glyph: Glyph) -> some View {
        let image = Image(systemName: glyph.systemName)
            .accessibilityLabel(glyph.accessibilityLabel)
        if let tint = glyph.tint {
            image.foregroundStyle(tint)
        } else {
            image
        }
    }
}

// MARK: - Add row

/// The last row of a list card that adds an item ("New Favorite", "Add Account"). Lines up with
/// `MoneyRow`: an accent "+" in the icon column and an accent title.
public struct AddRow: View {
    // MARK: - Constructors

    public init(
        _ title: String,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.action = action
    }

    // MARK: - UI Structure

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: Icons.DesignSystem.add)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Size.iconContainer, height: Size.iconContainer)
                    .background(AppColors.accentSoft, in: Circle())
                    .accessibilityHidden(true)
                Text(title)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.accent)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Private Variables

    private let title: String
    private let action: () -> Void
}

// MARK: - Category share row

/// Overview row: icon, name, amount, a share bar in the slice color and the percentage.
///
/// The percentage is always shown so slices are never identified by color alone.
public struct CategoryShareRow: View {
    // MARK: - Constructors

    /// - Parameters:
    ///   - share: 0...1, the bar's filled fraction.
    ///   - percentText: formatted percentage, e.g. "38%".
    ///   - isHighlighted: the row of the selected donut slice: a larger title and amount, a thicker bar
    ///     and a taller row, and the selected trait for VoiceOver.
    public init(
        iconId: String,
        title: String,
        amount: String,
        share: Double,
        percentText: String,
        color: Color,
        showsSeparator: Bool = false,
        isHighlighted: Bool = false
    ) {
        self.iconId = iconId
        self.title = title
        self.amount = amount
        self.share = min(max(share, 0), 1)
        self.percentText = percentText
        self.color = color
        self.showsSeparator = showsSeparator
        self.isHighlighted = isHighlighted
    }

    // MARK: - UI Structure

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            CategoryIconView(iconId: iconId)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    Text(title)
                        .font(isHighlighted ? AppFonts.title3 : AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                        .lineLimit(1)
                    Spacer(minLength: Spacing.xs)
                    Text(amount)
                        .font(isHighlighted ? AppFonts.amountTitle2 : AppFonts.amountRow)
                        .foregroundStyle(AppColors.Text.primary)
                        .fixedSize()
                }
                HStack(spacing: Spacing.xs) {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(AppColors.Fill.placeholder)
                            Capsule().fill(color).frame(width: proxy.size.width * share)
                        }
                    }
                    .frame(height: isHighlighted ? Constants.highlightedBarHeight : Constants.barHeight)
                    Text(percentText)
                        .font(AppFonts.footnote)
                        .monospacedDigit()
                        .foregroundStyle(AppColors.Text.secondary)
                        .frame(minWidth: Constants.percentWidth, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, isHighlighted ? Spacing.xs : 0)
        .frame(minHeight: Size.row)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, Spacing.md + Size.iconContainer + Spacing.sm)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }

    // MARK: - Private Variables

    private let iconId: String
    private let title: String
    private let amount: String
    private let share: Double
    private let percentText: String
    private let color: Color
    private let showsSeparator: Bool
    private let isHighlighted: Bool

    // MARK: - Constants

    private enum Constants {
        static let barHeight: CGFloat = 4
        static let highlightedBarHeight: CGFloat = 6
        static let percentWidth: CGFloat = 36
        static let separatorHeight: CGFloat = 1
    }
}

#if !os(Android)
#Preview {
    VStack(spacing: 0) {
        MoneyRow(iconId: "coffee", title: "Coffee", subtitle: "Food · Chase", amount: "$4.50", kind: .expense, showsSeparator: true)
        MoneyRow(iconId: "banknotes", title: "Salary", subtitle: "Income · Chase", amount: "$2,500.00", kind: .income, showsSeparator: true)
        MoneyRow(iconId: "grocery-bag", title: "Groceries", subtitle: "Groceries · Cash", trailing: .placeholder("Any amount"), kind: .expense, showsSeparator: true)
        MoneyRow(iconId: "wallet", title: "A very long default account name that truncates", titleGlyph: MoneyRow.Glyph(systemName: Icons.Accounts.defaultIndicator, accessibilityLabel: "Default account", tint: AppColors.accent), subtitle: "Cash · USD", trailing: .amount("$1,250.00"), kind: .balance(isNegative: false), showsSeparator: true)
        AddRow("New Favorite") {}
        CategoryShareRow(iconId: "cutlery", title: "Food", amount: "$420.00", share: 0.38, percentText: "38%", color: AppColors.Chart.color(at: 0), showsSeparator: true)
        CategoryShareRow(iconId: "cutlery", title: "Food", amount: "$420.00", share: 0.38, percentText: "38%", color: AppColors.Chart.color(at: 0), isHighlighted: true)
    }
    .cardBackground()
    .padding()
    .background(AppColors.Background.grouped)
}
#endif
