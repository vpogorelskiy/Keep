import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import SwiftUI

/// Income, Expense, Cash flow and Balance over the selected period. Hidden lines are left out, so
/// the Y axis rescales to the lines that remain.
struct TrendsLineChart: View {
    // MARK: - Public Variables

    let trends: TrendsData
    let visibleLines: [TrendLine]
    /// Week labels its days by weekday; other periods follow `trends.granularity`.
    let periodKind: DatePeriod
    let currencyCode: String
    /// Read by VoiceOver instead of the individual points, e.g. "Income: +$850.00, Expense: …".
    let accessibilitySummary: String

    // MARK: - UI Structure

    var body: some View {
        LineChart(
            series: visibleLines.map { line in
                LineChart.Series(
                    id: line.id,
                    color: OverviewChartColors.color(for: line),
                    values: trends.points(for: line).map(\.value.doubleValue)
                )
            },
            bucketCount: trends.bucketCount,
            bucketLabels: axis.labeledBuckets.map { LineChart.BucketLabel(bucket: $0, text: axis.label(for: $0)) },
            // Monthly and yearly buckets are per-period values, daily ones a running total.
            isSmooth: !trends.granularity.isCumulative,
            amountText: compactAmount
        )
        .frame(height: Constants.height)
        .padding(Spacing.md)
        .cardBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Strings.Overview.lineChartAccessibilityLabel)
        .accessibilityValue(accessibilitySummary)
        .accessibilityIdentifier(UITestIdentifiers.Overview.lineChart)
    }

    // MARK: - Private Variables

    private var axis: TrendsAxis {
        TrendsAxis(granularity: trends.granularity, bucketStarts: trends.bucketStarts, periodKind: periodKind, calendar: .current)
    }

    // MARK: - Constants

    private enum Constants {
        static let height: CGFloat = 220
    }
}

// MARK: - Private Methods

private extension TrendsLineChart {
    /// "$6K", "$2.5K", "$0", "55 тыс. ₽".
    func compactAmount(_ amount: Double) -> String {
        CurrencyFormatter.formatCompactNotation(amount: Decimal(amount), currencyCode: currencyCode)
    }
}

/// One Trends row: a toggle that doubles as the legend, the line's name, the period amount and the
/// change against the previous period.
struct TrendRow: View {
    // MARK: - Public Variables

    let line: TrendLine
    let title: String
    let amountText: String
    let amountColor: Color
    let changeText: String?
    let isOn: Bool
    let showsSeparator: Bool
    let onToggle: () -> Void

    // MARK: - UI Structure

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: Spacing.sm) {
                toggleIcon
                Text(title)
                    .font(AppFonts.body)
                    .foregroundStyle(isOn ? AppColors.Text.primary : AppColors.Text.secondary)
                    .lineLimit(1)
                Spacer(minLength: Spacing.xs)
                amounts
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xs)
            .frame(minHeight: Size.row)
            .overlay(alignment: .bottom) {
                if showsSeparator {
                    AppColors.separator
                        .frame(height: Constants.separatorHeight)
                        .padding(.leading, Spacing.md + Size.iconContainer + Spacing.sm)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(UITestIdentifiers.Overview.trendToggle(line: line.id))
    }

    /// A check in the line's color when on (white check on the color), an empty circle when off.
    private var toggleIcon: some View {
        Group {
            if isOn {
                Image(icon: Icons.Overview.trendOn)
                    .circleSymbolStyle(AppColors.Background.surface, on: OverviewChartColors.color(for: line))
            } else {
                Image(icon: Icons.Overview.trendOff)
                    .foregroundStyle(AppColors.Text.tertiary)
            }
        }
        .font(.title2)
        .frame(width: Size.iconContainer)
    }

    private var amounts: some View {
        VStack(alignment: .trailing, spacing: Constants.textSpacing) {
            Text(amountText)
                .font(AppFonts.amountRow)
                .foregroundStyle(isOn ? amountColor : AppColors.Text.secondary)
                .lineLimit(1)
                .minimumScaleFactor(Constants.amountMinimumScale)
            if let changeText {
                Text(changeText)
                    .font(AppFonts.footnote)
                    .monospacedDigit()
                    .foregroundStyle(AppColors.Text.secondary)
            }
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let textSpacing: CGFloat = 2
        static let amountMinimumScale: CGFloat = 0.7
        static let separatorHeight: CGFloat = 1
    }
}
