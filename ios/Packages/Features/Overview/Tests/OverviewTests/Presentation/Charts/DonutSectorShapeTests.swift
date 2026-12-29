import SwiftUI
import XCTest
@testable import Overview

/// Where a donut slice lies, and which taps hit it.
final class DonutSectorShapeTests: XCTestCase {
    // MARK: - Drawing

    func testQuarterSliceFillsTheTopRightCorner() {
        let path = sector(0, 0.25).path(in: rect)
        XCTAssertEqual(path.boundingRect.minX, 100, accuracy: 0.01)
        XCTAssertEqual(path.boundingRect.maxX, 200, accuracy: 0.01)
        XCTAssertEqual(path.boundingRect.minY, 0, accuracy: 0.01)
        XCTAssertEqual(path.boundingRect.maxY, 100, accuracy: 0.01)
    }

    func testSideInsetLeavesAGap() {
        let path = sector(0, 0.25, sideInset: 2, cornerRadius: 7).path(in: rect)
        XCTAssertEqual(path.boundingRect.minX, 102, accuracy: 0.01)
        XCTAssertEqual(path.boundingRect.maxY, 98, accuracy: 0.01)
        XCTAssertTrue(path.contains(sector(0, 0.25).midPoint(in: rect)))
    }

    func testFullTurnIsARingWithAHole() {
        let path = sector(0, 1, sideInset: 2, cornerRadius: 7).path(in: rect)
        XCTAssertEqual(path.boundingRect.width, 200, accuracy: 0.01)
        XCTAssertFalse(path.contains(CGPoint(x: 100, y: 100)))
        XCTAssertTrue(path.contains(CGPoint(x: 100, y: 10)), "no gap at 12 o'clock")
        for point in [CGPoint(x: 190, y: 100), CGPoint(x: 100, y: 190), CGPoint(x: 10, y: 100)] {
            XCTAssertTrue(path.contains(point), "the ring is closed at \(point)")
        }
    }

    func testShrunkSliceKeepsTheHole() {
        let sut = DonutSectorShape(startFraction: 0, endFraction: 1, innerRadiusRatio: 0.5, outerRadiusRatio: 0.8)
        let path = sut.path(in: rect)
        XCTAssertEqual(path.boundingRect.width, 160, accuracy: 0.01)
        XCTAssertFalse(path.contains(CGPoint(x: 100, y: 55)))
        XCTAssertTrue(path.contains(CGPoint(x: 100, y: 45)))
    }

    func testSliceThinnerThanItsGapDrawsNothing() {
        XCTAssertTrue(sector(0, 0.001, sideInset: 2, cornerRadius: 7).path(in: rect).isEmpty)
        XCTAssertTrue(sector(0.5, 0.5).path(in: rect).isEmpty)
    }

    // MARK: - Taps

    func testTapHitsTheSliceUnderTheFinger() {
        let right = CGPoint(x: 190, y: 100)
        XCTAssertTrue(sector(0, 0.5).contains(right, in: rect))
        XCTAssertFalse(sector(0.5, 1).contains(right, in: rect))
        let left = CGPoint(x: 10, y: 100)
        XCTAssertTrue(sector(0.5, 1).contains(left, in: rect))
        XCTAssertFalse(sector(0, 0.5).contains(left, in: rect))
    }

    func testTapInTheHoleOrOutsideTheRingHitsNothing() {
        XCTAssertFalse(sector(0, 1).contains(CGPoint(x: 100, y: 100), in: rect))
        XCTAssertFalse(sector(0, 1).contains(CGPoint(x: 1, y: 1), in: rect))
    }

    func testMidPointIsHalfwayAcrossTheRing() {
        let point = sector(0, 0.5).midPoint(in: rect)
        XCTAssertEqual(point.x, 175, accuracy: 0.01)
        XCTAssertEqual(point.y, 100, accuracy: 0.01)
    }

    // MARK: - Private Variables

    private let rect = CGRect(x: 0, y: 0, width: 200, height: 200)
}

// MARK: - Private Methods

private extension DonutSectorShapeTests {
    func sector(
        _ start: Double,
        _ end: Double,
        sideInset: CGFloat = 0,
        cornerRadius: CGFloat = 0
    ) -> DonutSectorShape {
        DonutSectorShape(
            startFraction: start,
            endFraction: end,
            innerRadiusRatio: 0.5,
            sideInset: sideInset,
            cornerRadius: cornerRadius
        )
    }
}
