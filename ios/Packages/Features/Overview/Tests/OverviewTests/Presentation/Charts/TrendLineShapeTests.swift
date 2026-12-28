import SwiftUI
import XCTest
@testable import Overview

/// The path of a trend line, straight and smoothed.
final class TrendLineShapeTests: XCTestCase {
    func testStraightLineGoesThroughItsPoints() {
        let points = [CGPoint(x: 0, y: 10), CGPoint(x: 20, y: 40), CGPoint(x: 40, y: 0)]
        let path = TrendLineShape(points: points, isSmooth: false).path(in: .zero)
        XCTAssertEqual(path.boundingRect, CGRect(x: 0, y: 0, width: 40, height: 40))
        XCTAssertEqual(path.currentPoint, points.last)
    }

    func testNoPointsDrawNothing() {
        XCTAssertTrue(TrendLineShape(points: [], isSmooth: true).path(in: .zero).isEmpty)
    }

    func testSmoothLineThroughPointsOnALineStaysOnIt() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 30, y: 30), CGPoint(x: 60, y: 60)]
        let controls = TrendLineShape(points: points, isSmooth: true).controlPoints(endingAt: 1)
        XCTAssertEqual(controls.first.x, controls.first.y, accuracy: 0.001)
        XCTAssertEqual(controls.second.x, controls.second.y, accuracy: 0.001)
        XCTAssertGreaterThan(controls.second.x, controls.first.x)
    }

    func testSmoothLineIsLevelAtASymmetricPeak() {
        let points = [CGPoint(x: 0, y: 50), CGPoint(x: 50, y: 0), CGPoint(x: 100, y: 50)]
        let sut = TrendLineShape(points: points, isSmooth: true)
        XCTAssertEqual(sut.controlPoints(endingAt: 1).second.y, 0, accuracy: 0.001)
        XCTAssertEqual(sut.controlPoints(endingAt: 2).first.y, 0, accuracy: 0.001)
    }

    func testEqualNeighborsGiveNoBrokenControlPoints() {
        let point = CGPoint(x: 10, y: 10)
        let controls = TrendLineShape(points: [point, point, CGPoint(x: 20, y: 20)], isSmooth: true).controlPoints(endingAt: 2)
        XCTAssertTrue(controls.first.x.isFinite && controls.first.y.isFinite)
        XCTAssertTrue(controls.second.x.isFinite && controls.second.y.isFinite)
    }
}
