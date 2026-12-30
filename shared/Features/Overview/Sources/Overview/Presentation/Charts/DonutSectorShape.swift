import SwiftUI

/// A ring sector of the donut, with a gap to its neighbors and rounded corners.
///
/// It runs from `startFraction` to `endFraction` of a full turn, clockwise from 12 o'clock. The radii are shares
/// of half the drawing square's side. The gap is cut parallel to the sector's sides, so it is equally wide at the
/// hole and at the edge.
struct DonutSectorShape: Shape {
    // MARK: - Public Variables

    let startFraction: Double
    let endFraction: Double
    let innerRadiusRatio: CGFloat
    var outerRadiusRatio: CGFloat = 1
    /// Cut off each side of the sector, in points.
    var sideInset: CGFloat = 0
    /// The corners of a sector too small for this radius are rounded less.
    var cornerRadius: CGFloat = 0

    /// Lets a slice grow and shrink with the selection. Android draws the new size at once: SkipUI doesn't animate
    /// custom shapes.
    var animatableData: CGFloat {
        get { outerRadiusRatio }
        set { outerRadiusRatio = newValue }
    }

    // MARK: - Public Methods

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let halfSide = min(rect.width, rect.height) / 2
        let outer = halfSide * outerRadiusRatio
        let inner = halfSide * innerRadiusRatio
        let sweep = (endFraction - startFraction) * Constants.fullTurn
        guard outer > inner, sweep > 0 else { return Path() }
        guard sweep < Constants.fullTurn - Constants.angleTolerance else {
            return Self.ring(center: center, inner: inner, outer: outer)
        }
        // Past a half turn the sides point away from each other, and only the ring's width limits the corners.
        let halfSweepSine = sin(min(sweep / 2, .pi / 2))
        // Where the inset sides meet: a narrow sector ends there, before it reaches the hole.
        let innerEdge = max(inner, sideInset / halfSweepSine)
        guard outer - innerEdge > Constants.minimumThickness else { return Path() }

        let outerCorner = min(
            cornerRadius,
            (outer - innerEdge) / 2,
            max((outer * halfSweepSine - sideInset) / (1 + halfSweepSine), 0)
        )
        let innerCorner = halfSweepSine < 1
            ? min(cornerRadius, (outer - innerEdge) / 2, max((innerEdge * halfSweepSine - sideInset) / (1 - halfSweepSine), 0))
            : min(cornerRadius, (outer - innerEdge) / 2)
        let start = Self.angle(atFraction: startFraction)
        let end = start + sweep
        return outline(Outline(
            center: center,
            start: start,
            end: end,
            outer: outer,
            inner: innerEdge,
            outerCorner: outerCorner,
            innerCorner: innerCorner
        ))
    }

    /// Whether `point` lies in the sector's part of the ring; the gap and the rounded corners count as inside.
    func contains(
        _ point: CGPoint,
        in rect: CGRect
    ) -> Bool {
        let halfSide = min(rect.width, rect.height) / 2
        let offset = CGSize(width: point.x - rect.midX, height: point.y - rect.midY)
        let radius = (offset.width * offset.width + offset.height * offset.height).squareRoot()
        guard radius >= halfSide * innerRadiusRatio, radius <= halfSide * outerRadiusRatio else { return false }
        var turn = (atan2(offset.height, offset.width) - Constants.top) / Constants.fullTurn
        if turn < 0 { turn += 1 }
        return turn >= startFraction && turn < endFraction
    }

    /// The point halfway along the sector and halfway across the ring.
    func midPoint(in rect: CGRect) -> CGPoint {
        let halfSide = min(rect.width, rect.height) / 2
        return Self.point(
            from: CGPoint(x: rect.midX, y: rect.midY),
            radius: halfSide * (outerRadiusRatio + innerRadiusRatio) / 2,
            angle: Self.angle(atFraction: (startFraction + endFraction) / 2)
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let fullTurn = 2 * Double.pi
        /// 12 o'clock in SwiftUI's angles (0 is 3 o'clock).
        static let top = -Double.pi / 2
        /// Shorter arcs are left out. SkipUI draws an arc without a sweep as a full circle.
        static let angleTolerance = 0.0001
        static let minimumThickness: CGFloat = 0.5
    }

    /// The measures of one sector; angles are in radians, on the sector's sides before the inset.
    fileprivate struct Outline {
        let center: CGPoint
        let start: Double
        let end: Double
        let outer: CGFloat
        let inner: CGFloat
        let outerCorner: CGFloat
        let innerCorner: CGFloat
    }
}

// MARK: - Private Methods

private extension DonutSectorShape {
    static func angle(atFraction fraction: Double) -> Double {
        Constants.top + Constants.fullTurn * fraction
    }

    static func point(
        from center: CGPoint,
        radius: CGFloat,
        angle: Double
    ) -> CGPoint {
        CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
    }

    static func ring(
        center: CGPoint,
        inner: CGFloat,
        outer: CGFloat
    ) -> Path {
        var path = Path()
        // Two half turns each: Android draws nothing for an arc of a full turn.
        path.addArc(center: center, radius: outer, startAngle: .zero, endAngle: .degrees(180), clockwise: false)
        path.addArc(center: center, radius: outer, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        path.closeSubpath()
        // The other way round, so the inner circle is a hole under the non-zero fill rule.
        path.move(to: CGPoint(x: center.x + inner, y: center.y))
        path.addArc(center: center, radius: inner, startAngle: .degrees(360), endAngle: .degrees(180), clockwise: true)
        path.addArc(center: center, radius: inner, startAngle: .degrees(180), endAngle: .zero, clockwise: true)
        path.closeSubpath()
        return path
    }

    /// Clockwise around the sector: start side, outer edge, end side, inner edge, with an arc in each corner.
    func outline(_ sector: Outline) -> Path {
        let outerCenterRadius = sector.outer - sector.outerCorner
        let outerTurn = asin(min((sideInset + sector.outerCorner) / outerCenterRadius, 1))
        let innerCenterRadius = sector.inner + sector.innerCorner
        let innerTurn = asin(min((sideInset + sector.innerCorner) / innerCenterRadius, 1))
        // On screen angles grow clockwise, so the start side's normal points a quarter turn back.
        let quarter = Double.pi / 2

        var path = Path()
        let firstCorner = Self.point(from: sector.center, radius: outerCenterRadius, angle: sector.start + outerTurn)
        path.move(to: Self.point(from: firstCorner, radius: sector.outerCorner, angle: sector.start - quarter))
        addArc(to: &path, center: firstCorner, radius: sector.outerCorner, from: sector.start - quarter, to: sector.start + outerTurn)
        addArc(to: &path, center: sector.center, radius: sector.outer, from: sector.start + outerTurn, to: sector.end - outerTurn)
        let secondCorner = Self.point(from: sector.center, radius: outerCenterRadius, angle: sector.end - outerTurn)
        addArc(to: &path, center: secondCorner, radius: sector.outerCorner, from: sector.end - outerTurn, to: sector.end + quarter)
        let thirdCorner = Self.point(from: sector.center, radius: innerCenterRadius, angle: sector.end - innerTurn)
        addArc(to: &path, center: thirdCorner, radius: sector.innerCorner, from: sector.end + quarter, to: sector.end - innerTurn + .pi)
        addArc(to: &path, center: sector.center, radius: sector.inner, from: sector.end - innerTurn, to: sector.start + innerTurn)
        let fourthCorner = Self.point(from: sector.center, radius: innerCenterRadius, angle: sector.start + innerTurn)
        addArc(
            to: &path,
            center: fourthCorner,
            radius: sector.innerCorner,
            from: sector.start + innerTurn + .pi,
            to: sector.start + 3 * quarter
        )
        path.closeSubpath()
        return path
    }

    /// Joins the path to the arc's start and draws the arc, or only its end point when there is nothing to draw.
    func addArc(
        to path: inout Path,
        center: CGPoint,
        radius: CGFloat,
        from start: Double,
        to end: Double
    ) {
        path.addLine(to: Self.point(from: center, radius: radius, angle: start))
        guard radius > 0, abs(end - start) > Constants.angleTolerance else { return }
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .radians(start),
            endAngle: .radians(end),
            clockwise: end < start
        )
    }
}
