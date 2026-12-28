import Assets
import CoreUI
import SwiftUI

/// Lines over numbered buckets: gridlines with amounts on the trailing side, bucket labels underneath.
///
/// Drawn from shapes and texts, so it looks the same on both platforms.
struct LineChart: View {
    /// One line of the chart.
    struct Series: Identifiable {
        // MARK: - Public Variables

        let id: String
        let color: Color
        /// The value of every bucket, from the first one.
        let values: [Double]
    }

    /// A label under a 1-based bucket.
    struct BucketLabel: Identifiable {
        // MARK: - Public Variables

        let bucket: Int
        let text: String

        var id: Int { bucket }
    }

    // MARK: - Public Variables

    let series: [Series]
    let bucketCount: Int
    let bucketLabels: [BucketLabel]
    /// Draws a smooth line with a mark on every point; otherwise straight segments with a mark on the last one.
    let isSmooth: Bool
    let amountText: (Double) -> String

    // MARK: - UI Structure

    var body: some View {
        let scale = TrendsChartScale(values: series.flatMap(\.values), bucketCount: bucketCount)
        VStack(spacing: Constants.bucketLabelSpacing) {
            HStack(spacing: Constants.amountLabelSpacing) {
                plot(scale: scale)
                amountLabels(scale: scale)
            }
            HStack(spacing: Constants.amountLabelSpacing) {
                bucketLabelRow(scale: scale)
                // Keeps the row as wide as the plot.
                amountColumn(scale: scale)
                    .frame(height: 0)
            }
        }
    }

    // MARK: - Constants

    private enum Constants {
        /// Room for the first and last bucket labels, which are centered on their points.
        static let sidePadding: CGFloat = 12
        static let lineWidth: CGFloat = 2.5
        static let gridlineWidth: CGFloat = 0.5
        /// Diameter of the marks on every point.
        static let pointDiameter: CGFloat = 6.8
        /// Diameter of the mark on a line's last point.
        static let endPointDiameter: CGFloat = 8.8
        static let amountLabelSpacing: CGFloat = 5
        static let bucketLabelSpacing: CGFloat = 4
    }
}

// MARK: - Private Methods

private extension LineChart {
    func plot(scale: TrendsChartScale) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                ForEach(scale.yTicks, id: \.self) { tick in
                    AppColors.separator
                        .frame(width: geometry.size.width, height: Constants.gridlineWidth)
                        .position(x: geometry.size.width / 2, y: scale.y(of: tick, height: geometry.size.height))
                }
                ForEach(series) { line in
                    lineView(line, scale: scale, size: geometry.size)
                }
            }
        }
    }

    @ViewBuilder
    func lineView(
        _ line: Series,
        scale: TrendsChartScale,
        size: CGSize
    ) -> some View {
        let points = line.values.enumerated().map { index, value in
            CGPoint(
                x: scale.x(ofBucket: index + 1, width: size.width, padding: Constants.sidePadding),
                y: scale.y(of: value, height: size.height)
            )
        }
        let marked = isSmooth ? points : Array(points.suffix(1))
        let diameter = isSmooth ? Constants.pointDiameter : Constants.endPointDiameter
        TrendLineShape(points: points, isSmooth: isSmooth)
            .stroke(line.color, style: StrokeStyle(lineWidth: Constants.lineWidth, lineCap: .round, lineJoin: .round))
        ForEach(Array(marked.enumerated()), id: \.offset) { _, point in
            Circle()
                .fill(line.color)
                .frame(width: diameter, height: diameter)
                .position(x: point.x, y: point.y)
        }
    }

    func amountLabels(scale: TrendsChartScale) -> some View {
        amountColumn(scale: scale)
            .frame(maxHeight: .infinity)
            .overlay {
                GeometryReader { geometry in
                    ForEach(scale.yTicks, id: \.self) { tick in
                        label(amountText(tick))
                            .frame(width: geometry.size.width, alignment: .leading)
                            .position(x: geometry.size.width / 2, y: scale.y(of: tick, height: geometry.size.height))
                    }
                }
            }
    }

    /// Invisible: as wide as the widest amount.
    func amountColumn(scale: TrendsChartScale) -> some View {
        ZStack {
            ForEach(scale.yTicks, id: \.self) { tick in
                label(amountText(tick))
            }
        }
        .hidden()
    }

    func bucketLabelRow(scale: TrendsChartScale) -> some View {
        // Invisible: gives the row a label's height.
        label(bucketLabels.first?.text ?? "")
            .hidden()
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { geometry in
                    ForEach(bucketLabels) { bucketLabel in
                        label(bucketLabel.text)
                            .position(
                                x: scale.x(
                                    ofBucket: bucketLabel.bucket,
                                    width: geometry.size.width,
                                    padding: Constants.sidePadding
                                ),
                                y: geometry.size.height / 2
                            )
                    }
                }
            }
    }

    func label(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.captionEmphasized)
            .foregroundStyle(AppColors.Text.secondary)
            .lineLimit(1)
            .fixedSize()
    }
}
