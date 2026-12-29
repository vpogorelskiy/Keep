import SwiftUI

/// A line through points, straight or smoothed; `points` are in the shape's own coordinates.
struct TrendLineShape: Shape {
    // MARK: - Public Variables

    let points: [CGPoint]
    let isSmooth: Bool

    // MARK: - Public Methods

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for index in points.indices.dropFirst() {
            guard isSmooth else {
                path.addLine(to: points[index])
                continue
            }
            let controls = controlPoints(endingAt: index)
            path.addCurve(to: points[index], control1: controls.first, control2: controls.second)
        }
        return path
    }

    /// The Bézier control points of the segment from the point before `index` to `index`.
    ///
    /// A centripetal Catmull-Rom spline: it passes through every point and doesn't loop between unevenly spaced ones.
    func controlPoints(endingAt index: Int) -> (first: CGPoint, second: CGPoint) {
        let start = points[index - 1]
        let end = points[index]
        let before = index >= 2 ? points[index - 2] : start
        let after = index + 1 < points.count ? points[index + 1] : end
        let previousKnot = Self.knot(before, start)
        let knot = Self.knot(start, end)
        let nextKnot = Self.knot(end, after)
        return (
            Self.control(at: start, toward: end, awayFrom: before, knot: knot, outerKnot: previousKnot),
            Self.control(at: end, toward: start, awayFrom: after, knot: knot, outerKnot: nextKnot)
        )
    }

    // MARK: - Constants

    private enum Constants {
        /// Neighbors closer than this have no direction of their own.
        static let minimumKnot: CGFloat = 0.0001
    }
}

// MARK: - Private Methods

private extension TrendLineShape {
    /// The spline's parameter distance: the square root of the points' distance.
    static func knot(
        _ from: CGPoint,
        _ to: CGPoint
    ) -> CGFloat {
        let dx = to.x - from.x
        let dy = to.y - from.y
        return (dx * dx + dy * dy).squareRoot().squareRoot()
    }

    static func control(
        at point: CGPoint,
        toward next: CGPoint,
        awayFrom outer: CGPoint,
        knot: CGFloat,
        outerKnot: CGFloat
    ) -> CGPoint {
        guard outerKnot > Constants.minimumKnot, knot > Constants.minimumKnot else { return point }
        let squared = knot * knot
        let outerSquared = outerKnot * outerKnot
        let weight = 2 * outerSquared + 3 * outerKnot * knot + squared
        let divisor = 3 * outerKnot * (outerKnot + knot)
        return CGPoint(
            x: (point.x * weight - outer.x * squared + next.x * outerSquared) / divisor,
            y: (point.y * weight - outer.y * squared + next.y * outerSquared) / divisor
        )
    }
}
