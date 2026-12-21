import Assets
import SwiftUI

// MARK: - Summary card

/// The period or net-worth summary: a caption, a large amount and optional detail lines
/// (Assets / Liabilities, Income / Expenses).
public struct SummaryCard: View {
    public struct Detail: Identifiable {
        public let id: String
        let label: String
        let amount: String
        let kind: MoneyKind
        let systemImage: String?

        /// - Parameter systemImage: optional small symbol before the label (↙ Income, ↗ Expenses).
        public init(label: String, amount: String, kind: MoneyKind, systemImage: String? = nil) {
            self.id = label
            self.label = label
            self.amount = amount
            self.kind = kind
            self.systemImage = systemImage
        }
    }

    private let caption: String
    private let amount: String
    private let kind: MoneyKind
    private let amountStyle: AmountText.Style
    private let details: [Detail]

    /// - Parameter amountStyle: `.title` (28pt) by default; `.hero` (40pt) for a screen's main total.
    public init(
        caption: String,
        amount: String,
        kind: MoneyKind,
        amountStyle: AmountText.Style = .title,
        details: [Detail] = []
    ) {
        self.caption = caption
        self.amount = amount
        self.kind = kind
        self.amountStyle = amountStyle
        self.details = details
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(caption)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
            AmountText(amount, kind: kind, style: amountStyle)
            if !details.isEmpty {
                HStack(alignment: .top, spacing: Spacing.md) {
                    ForEach(Array(details.enumerated()), id: \.element.id) { index, detail in
                        if index > 0 {
                            AppColors.separator
                                .frame(width: Constants.dividerWidth)
                                .frame(maxHeight: .infinity)
                        }
                        detailView(detail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxs)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.md)
        .cardBackground()
        .accessibilityElement(children: .combine)
    }

    private func detailView(_ detail: Detail) -> some View {
        VStack(alignment: .leading, spacing: Constants.detailSpacing) {
            HStack(spacing: Spacing.xxs) {
                if let systemImage = detail.systemImage {
                    Image(systemName: systemImage)
                        .font(AppFonts.caption)
                        .accessibilityHidden(true)
                }
                Text(detail.label)
            }
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            Text(MoneyFormatting.signedText(detail.amount, kind: detail.kind))
                .font(AppFonts.subheadlineEmphasized)
                .monospacedDigit()
                .foregroundStyle(MoneyFormatting.color(for: detail.kind))
        }
    }

    private enum Constants {
        static let detailSpacing: CGFloat = 2
        static let dividerWidth: CGFloat = 1
    }
}

// MARK: - Favorite tile

/// A Favorites grid tile. Every tile has the same height: favorites without a fixed amount show
/// `anyAmountText` instead of leaving a gap.
public struct FavoriteTile: View {
    private enum Content {
        case favorite(iconId: String, title: String, amount: String?, kind: MoneyKind, anyAmountText: String)
        case add(title: String)
    }

    private let content: Content
    private let action: () -> Void

    public init(
        iconId: String,
        title: String,
        amount: String?,
        kind: MoneyKind,
        anyAmountText: String,
        action: @escaping () -> Void
    ) {
        self.content = .favorite(iconId: iconId, title: title, amount: amount, kind: kind, anyAmountText: anyAmountText)
        self.action = action
    }

    /// The "New Favorite" tile at the end of the grid; also the empty state.
    public init(addTitle: String, action: @escaping () -> Void) {
        self.content = .add(title: addTitle)
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            tileContent
                .frame(maxWidth: .infinity, minHeight: Constants.height, alignment: .topLeading)
                .padding(Spacing.sm)
                .cardBackground()
                .contentShape(RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var tileContent: some View {
        switch content {
        case let .favorite(iconId, title, amount, kind, anyAmountText):
            VStack(alignment: .leading, spacing: Spacing.xs) {
                CategoryIconView(iconId: iconId)
                Spacer(minLength: 0)
                Text(title)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.Text.primary)
                    .lineLimit(1)
                if let amount {
                    AmountText(amount, kind: kind)
                } else {
                    Text(anyAmountText)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.secondary)
                }
            }
        case let .add(title):
            VStack(spacing: Spacing.xs) {
                Image(systemName: Icons.DesignSystem.add)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Size.iconContainer, height: Size.iconContainer)
                    .background(AppColors.accentSoft, in: Circle())
                Text(title)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.accent)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private enum Constants {
        static let height: CGFloat = 94
    }
}

// MARK: - Plan option

/// The selected plan gets an accent outline and a filled check, never only a fill.
public struct PlanOptionView: View {
    private let title: String
    private let price: String
    private let detail: String?
    private let badge: String?
    private let isSelected: Bool
    private let action: () -> Void

    public init(
        title: String,
        price: String,
        detail: String? = nil,
        badge: String? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.price = price
        self.detail = detail
        self.badge = badge
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: isSelected ? Icons.DesignSystem.selected : Icons.DesignSystem.unselected)
                    .font(.title3)
                    .foregroundStyle(isSelected ? AppColors.accent : AppColors.Text.tertiary)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(AppFonts.headline)
                        .foregroundStyle(AppColors.Text.primary)
                    Text(price)
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                    if let detail {
                        Text(detail)
                            .font(AppFonts.footnote)
                            .foregroundStyle(AppColors.Text.secondary)
                    }
                }
                Spacer(minLength: 0)
                if let badge {
                    Text(badge)
                        .font(AppFonts.captionEmphasized)
                        .foregroundStyle(AppColors.accent)
                        .padding(.horizontal, Constants.badgeHorizontalPadding)
                        .padding(.vertical, Spacing.xxs)
                        .background(AppColors.accentSoft, in: Capsule())
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Constants.verticalPadding)
            .cardBackground(.raised)
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)
                        .strokeBorder(AppColors.accent, lineWidth: Constants.selectedBorderWidth)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private enum Constants {
        static let verticalPadding: CGFloat = 13
        static let badgeHorizontalPadding: CGFloat = 10
        static let selectedBorderWidth: CGFloat = 2
    }
}

#if !os(Android)
#Preview {
    ScrollView {
        VStack(spacing: Spacing.md) {
            SummaryCard(
                caption: "October 2026",
                amount: "$1,840.25",
                kind: .balance(isNegative: false),
                details: [
                    .init(label: "Income", amount: "$2,500.00", kind: .income),
                    .init(label: "Expenses", amount: "$659.75", kind: .expense),
                ]
            )
            HStack(spacing: Spacing.sm) {
                FavoriteTile(iconId: "coffee", title: "Coffee", amount: "$4.50", kind: .expense, anyAmountText: "Any amount") {}
                FavoriteTile(iconId: "grocery-bag", title: "Groceries", amount: nil, kind: .expense, anyAmountText: "Any amount") {}
                FavoriteTile(addTitle: "New Favorite") {}
            }
            PlanOptionView(title: "Yearly", price: "$19.99 / year · $1.67 / month", badge: "Save 16%", isSelected: true) {}
            PlanOptionView(title: "Lifetime", price: "$29.99 once", isSelected: false) {}
        }
        .padding()
    }
    .background(AppColors.Background.grouped)
}
#endif
