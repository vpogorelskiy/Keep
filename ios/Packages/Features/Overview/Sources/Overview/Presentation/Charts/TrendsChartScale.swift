import Foundation

/// The value range and gridlines of the line chart, and where buckets and values lie in its plot.
struct TrendsChartScale: Equatable {
    // MARK: - Public Variables

    /// The chart's lower and upper edge: zero up to a rounded top value, so the highest line sits below the top.
    ///
    /// It goes below zero only for a dip larger than a small share of the top value.
    let yDomain: ClosedRange<Double>
    /// The amounts that get a gridline and a label, from the lowest up.
    let yTicks: [Double]
    let bucketCount: Int

    // MARK: - Constructors

    init(
        values: [Double],
        bucketCount: Int
    ) {
        let upper = Self.niceCeiling(max(values.max() ?? 0, 0))
        let lowest = min(values.min() ?? 0, 0)
        let lower = -lowest > upper * Constants.ignoredDipShare ? -Self.niceCeiling(-lowest) : 0
        yDomain = lower...max(upper, lower + 1)
        yTicks = Self.ticks(in: yDomain)
        self.bucketCount = bucketCount
    }

    // MARK: - Public Methods

    /// Where the 1-based `bucket` lies between the plot's sides, `padding` points in from both.
    func x(
        ofBucket bucket: Int,
        width: CGFloat,
        padding: CGFloat
    ) -> CGFloat {
        guard bucketCount > 1 else { return width / 2 }
        return padding + (width - 2 * padding) * CGFloat(bucket - 1) / CGFloat(bucketCount - 1)
    }

    /// Where `value` lies below the top of a plot `height` points high.
    func y(
        of value: Double,
        height: CGFloat
    ) -> CGFloat {
        height * CGFloat((yDomain.upperBound - value) / (yDomain.upperBound - yDomain.lowerBound))
    }

    // MARK: - Constants

    private enum Constants {
        /// A dip below zero smaller than this share of the top value doesn't extend the range.
        static let ignoredDipShare = 0.05
        /// Rounded steps for the edges of the range, times a power of ten.
        static let niceSteps: [Double] = [1, 2, 2.5, 5, 10]
        static let intervalCount: Double = 4
        /// The empty chart runs from 0 to 1: closer gridlines would repeat its rounded labels.
        static let minimumStep = 0.5
        /// Keeps a tick that rounding puts just past the range's edge.
        static let tickTolerance = 0.001
    }
}

// MARK: - Private Methods

private extension TrendsChartScale {
    /// The smallest 1, 2, 2.5 or 5 × 10ⁿ at or above `value`.
    static func niceCeiling(_ value: Double) -> Double {
        guard value > 0 else { return 0 }
        let magnitude = pow(10, floor(log10(value)))
        let step = Constants.niceSteps.first { $0 * magnitude >= value } ?? 10
        return step * magnitude
    }

    static func ticks(in domain: ClosedRange<Double>) -> [Double] {
        let step = max(niceCeiling((domain.upperBound - domain.lowerBound) / Constants.intervalCount), Constants.minimumStep)
        let first = Int((domain.lowerBound / step - Constants.tickTolerance).rounded(.up))
        let last = Int((domain.upperBound / step + Constants.tickTolerance).rounded(.down))
        guard first <= last else { return [] }
        return (first...last).map { Double($0) * step }
    }
}
