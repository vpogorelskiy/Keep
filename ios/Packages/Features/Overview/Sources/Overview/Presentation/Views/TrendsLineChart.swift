import Assets
import Charts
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
        Chart {
            ForEach(visibleLines) { line in
                lineMarks(for: line)
            }
        }
        .chartLegend(.hidden)
        .chartXScale(
            domain: Constants.firstBucket...max(trends.bucketCount, Constants.firstBucket),
            range: .plotDimension(padding: Constants.xAxisPadding)
        )
        .chartYScale(domain: yDomain)
        .chartXAxis {
            AxisMarks(values: axis.labeledBuckets) { value in
                AxisValueLabel(anchor: .top, collisionResolution: .disabled) {
                    if let bucket = value.as(Int.self) {
                        Text(axis.label(for: bucket))
                    }
                }
                .font(AppFonts.captionEmphasized)
                .foregroundStyle(AppColors.Text.secondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: Constants.yAxisTickCount)) { value in
                AxisGridLine()
                    .foregroundStyle(AppColors.separator)
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(compactAmount(amount))
                    }
                }
                .font(AppFonts.captionEmphasized)
                .foregroundStyle(AppColors.Text.secondary)
            }
        }
        .frame(height: Constants.height)
        .padding(Spacing.md)
        .cardBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Strings.Overview.lineChartAccessibilityLabel)
        .accessibilityValue(accessibilitySummary)
        .accessibilityIdentifier(UITestIdentifiers.Overview.lineChart)
    }

    // MARK: - Private Variables

    /// Monthly and yearly buckets are per-period values: every point is marked and the line is smooth.
    private var isPerPeriod: Bool { !trends.granularity.isCumulative }

    private var axis: TrendsAxis {
        TrendsAxis(granularity: trends.granularity, bucketStarts: trends.bucketStarts, periodKind: periodKind, calendar: .current)
    }

    /// Zero up to a rounded top value (like the mockup's $6K), so the highest line sits below the
    /// top gridline. Goes below zero only for a dip larger than `ignoredDipShare` of the top value.
    private var yDomain: ClosedRange<Double> {
        let values = visibleLines.flatMap { trends.points(for: $0) }.map(\.value.doubleValue)
        let upper = Self.niceCeiling(max(values.max() ?? 0, 0))
        let lowest = min(values.min() ?? 0, 0)
        let lower = -lowest > upper * Constants.ignoredDipShare ? -Self.niceCeiling(-lowest) : 0
        return lower...max(upper, lower + 1)
    }

    // MARK: - Constants

    private enum Constants {
        static let height: CGFloat = 220
        /// Room for the first and last x labels, which are centered on their ticks.
        static let xAxisPadding: CGFloat = 12
        /// A dip below zero smaller than this share of the top value doesn't extend the axis.
        static let ignoredDipShare = 0.05
        /// Rounded steps for the top of the Y axis, times a power of ten.
        static let niceSteps: [Double] = [1, 2, 2.5, 5, 10]
        static let lineWidth: CGFloat = 2.5
        static let monthSymbolSize: CGFloat = 36
        static let endSymbolSize: CGFloat = 60
        static let yAxisTickCount = 4
        static let firstBucket = 1
    }
}

// MARK: - Private Methods

private extension TrendsLineChart {
    /// The smallest 1, 2, 2.5 or 5 × 10ⁿ at or above `value`.
    static func niceCeiling(_ value: Double) -> Double {
        guard value > 0 else { return 0 }
        let magnitude = pow(10, floor(log10(value)))
        let step = Constants.niceSteps.first { $0 * magnitude >= value } ?? Constants.niceSteps.last ?? 1
        return step * magnitude
    }

    /// Monthly and yearly buckets show every point; daily ones only the latest.
    @ChartContentBuilder
    func lineMarks(for line: TrendLine) -> some ChartContent {
        let points = trends.points(for: line)
        let color = OverviewChartColors.color(for: line)
        ForEach(points) { point in
            LineMark(
                x: .value("Bucket", point.bucket),
                y: .value("Amount", point.value.doubleValue),
                series: .value("Line", line.rawValue)
            )
            .foregroundStyle(color)
            .interpolationMethod(isPerPeriod ? .catmullRom : .linear)
            .lineStyle(StrokeStyle(lineWidth: Constants.lineWidth, lineCap: .round, lineJoin: .round))

            if isPerPeriod || point.bucket == points.last?.bucket {
                PointMark(
                    x: .value("Bucket", point.bucket),
                    y: .value("Amount", point.value.doubleValue)
                )
                .foregroundStyle(color)
                .symbolSize(isPerPeriod ? Constants.monthSymbolSize : Constants.endSymbolSize)
            }
        }
    }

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
        Image(systemName: isOn ? Icons.Overview.trendOn : Icons.Overview.trendOff)
            .symbolRenderingMode(isOn ? .palette : .monochrome)
            .foregroundStyle(
                isOn ? AnyShapeStyle(AppColors.Background.surface) : AnyShapeStyle(AppColors.Text.tertiary),
                isOn ? AnyShapeStyle(OverviewChartColors.color(for: line)) : AnyShapeStyle(AppColors.Text.tertiary)
            )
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
