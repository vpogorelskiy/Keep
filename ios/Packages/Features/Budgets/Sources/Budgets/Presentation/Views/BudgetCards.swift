import Assets
import CoreUI
import SwiftUI

/// Spending, Income and Savings (Penpot "Budget / …").
///
/// The actual value and its caption on the left, the reference (plan, expected, previous month) and its
/// caption on the right, then the bar and the footer. Values come first and captions sit under them, so a
/// long caption never moves a value.
struct BudgetSummaryCard: View {
    // MARK: - Public Variables

    let card: BudgetTabViewState.SummaryCard

    // MARK: - UI Structure

    var body: some View {
        BudgetSummaryCardContent(card: card)
            .padding(Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(card.accessibilityLabel)
    }
}

/// The figures, bar and footer of a `BudgetSummaryCard` without its padding and background.
///
/// So Home's This month card can put them in a button and add a link under them.
struct BudgetSummaryCardContent: View {
    // MARK: - Public Variables

    let card: BudgetTabViewState.SummaryCard

    // MARK: - UI Structure

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Grid(alignment: .leading, horizontalSpacing: Spacing.sm, verticalSpacing: Spacing.xxs) {
                GridRow(alignment: .firstTextBaseline) {
                    Text(card.value)
                        .font(valueFont)
                        .foregroundStyle(card.valueStyle.color)
                        .lineLimit(1)
                        .minimumScaleFactor(Constants.amountMinimumScale)
                        .fillsRowLeading()
                    if let reference = card.reference {
                        Text(reference.value)
                            .font(AppFonts.amountRow)
                            .foregroundStyle(reference.style.color)
                            .lineLimit(1)
                            .minimumScaleFactor(Constants.amountMinimumScale)
                            .gridColumnAlignment(.trailing)
                    }
                }
                GridRow(alignment: .firstTextBaseline) {
                    Text(card.caption)
                        .font(captionFont)
                        .foregroundStyle(AppColors.Text.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .fillsRowLeading()
                    if let reference = card.reference {
                        Text(reference.caption)
                            .font(captionFont)
                            .foregroundStyle(AppColors.Text.secondary)
                            .fixedSize()
                    }
                }
            }
            if let bar = card.bar {
                BudgetProgressBar(bar: bar, height: card.size == .compact ? Constants.thinBarHeight : Constants.barHeight)
            }
            if let footer = card.footer {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    Text(footer.text)
                        .font(AppFonts.footnoteEmphasized)
                        .foregroundStyle(footer.style.color)
                    Spacer(minLength: 0)
                    if let detail = footer.detail {
                        Text(detail)
                            .font(AppFonts.footnote)
                            .foregroundStyle(AppColors.Text.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var valueFont: Font {
        switch card.size {
        case .large: AppFonts.amountTitle
        case .medium: AppFonts.amountTitle2
        case .compact: AppFonts.amountRow
        }
    }

    private var captionFont: Font {
        card.size == .compact ? AppFonts.footnote : AppFonts.subheadline
    }

    // MARK: - Constants

    private enum Constants {
        static let barHeight: CGFloat = 8
        static let thinBarHeight: CGFloat = 6
        /// Amounts shrink to fit one line rather than wrap or truncate at large text sizes.
        static let amountMinimumScale: CGFloat = 0.6
    }
}

/// A planned category or Everything else: icon, name and the difference, bar with pace, "X of Y" and
/// "left"/"over" under the difference.
struct BudgetLineRow: View {
    // MARK: - Public Variables

    let line: BudgetTabViewState.LineRow
    let showsSeparator: Bool

    // MARK: - UI Structure

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            icon
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(line.title)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                    Spacer(minLength: Spacing.xs)
                    Text(line.value)
                        .font(AppFonts.amountRow)
                        .foregroundStyle(line.statusStyle.color)
                        // Never shrunk or truncated: a long category name wraps instead.
                        .fixedSize()
                }
                BudgetProgressBar(bar: line.bar, height: Constants.barHeight)
                HStack(alignment: .firstTextBaseline) {
                    Text(line.caption)
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                    Spacer(minLength: Spacing.xs)
                    Text(line.statusWord)
                        .font(AppFonts.footnote)
                        .foregroundStyle(line.statusStyle.color)
                }
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, Spacing.md + Size.iconContainer + Spacing.sm)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.title)
        .accessibilityValue(line.accessibilityValue)
    }

    @ViewBuilder private var icon: some View {
        if let iconId = line.iconId {
            CategoryIconView(iconId: iconId)
        } else {
            Image(icon: Icons.Budgets.everythingElse)
                .font(AppFonts.subheadlineEmphasized)
                .foregroundStyle(AppColors.Text.secondary)
                .frame(width: Size.iconContainer, height: Size.iconContainer)
                .background(AppColors.Background.iconContainer, in: Circle())
                .accessibilityHidden(true)
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let barHeight: CGFloat = 6
        static let separatorHeight: CGFloat = 1
    }
}

/// A rounded bar filled to `fraction` (full past 1).
///
/// With an optional pace tick, a notch where the plan sits, or, for a negative value, a fill up to a zero
/// dot.
struct BudgetProgressBar: View {
    // MARK: - Public Variables

    let bar: BudgetTabViewState.Bar
    let height: CGFloat

    // MARK: - UI Structure

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColors.Fill.placeholder)
                Capsule()
                    .fill(bar.style.color)
                    .frame(width: fillWidth(total: width))
                if case let .planNotch(planMark) = bar.marker {
                    Rectangle()
                        .fill(AppColors.Background.surface)
                        .frame(width: Constants.notchWidth, height: height)
                        .offset(x: clamped(width * planMark - Constants.notchWidth / 2, width: width, mark: Constants.notchWidth))
                }
                if case let .zeroDot(zeroAt) = bar.marker {
                    Circle()
                        .fill(AppColors.Text.secondary)
                        .overlay(Circle().stroke(AppColors.Background.surface, lineWidth: Constants.dotRing))
                        .frame(width: Constants.dotSize, height: Constants.dotSize)
                        .offset(x: clamped(width * zeroAt - Constants.dotSize / 2, width: width, mark: Constants.dotSize))
                }
                if let pace = bar.pace {
                    RoundedRectangle(cornerRadius: Constants.markerWidth / 2)
                        .fill(AppColors.Text.primary)
                        .frame(width: Constants.markerWidth, height: height + Constants.markerOverhang * 2)
                        .offset(x: clamped(width * pace - Constants.markerWidth / 2, width: width, mark: Constants.markerWidth))
                }
            }
        }
        .frame(height: height)
        .padding(.vertical, verticalPadding)
        .accessibilityHidden(true)
    }

    // MARK: - Constants

    private enum Constants {
        static let markerWidth: CGFloat = 2
        static let markerOverhang: CGFloat = 4
        static let notchWidth: CGFloat = 2
        static let dotSize: CGFloat = 12
        static let dotRing: CGFloat = 2
    }
}

// MARK: - Private Methods

private extension BudgetProgressBar {
    var verticalPadding: CGFloat {
        if bar.pace != nil { return Constants.markerOverhang }
        if case .zeroDot = bar.marker { return (Constants.dotSize - height) / 2 }
        return 0
    }

    func fillWidth(total: CGFloat) -> CGFloat {
        guard bar.fraction > 0 else { return 0 }
        return max(min(CGFloat(bar.fraction), 1) * total, height)
    }

    func clamped(
        _ offset: CGFloat,
        width: CGFloat,
        mark: CGFloat
    ) -> CGFloat {
        min(max(offset, 0), width - mark)
    }
}

extension BudgetTabViewState.Style {
    var color: Color {
        switch self {
        case .primary: AppColors.Text.primary
        case .accent: AppColors.accent
        case .income: AppColors.Money.income
        case .warning: AppColors.Money.warning
        case .negative: AppColors.Money.negative
        }
    }
}
