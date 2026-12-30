import XCTest
@testable import Overview

/// The line chart's value range, its gridlines and where points lie.
final class TrendsChartScaleTests: XCTestCase {
    // MARK: - Range

    func testTopIsRoundedUpFromTheHighestValue() {
        XCTAssertEqual(scale([1200, 5200]).yDomain, 0...10_000)
        XCTAssertEqual(scale([1200, 2300]).yDomain, 0...2500)
        XCTAssertEqual(scale([1000]).yDomain, 0...1000, "a rounded value is its own top")
    }

    func testSmallDipBelowZeroDoesNotExtendTheRange() {
        XCTAssertEqual(scale([5000, -200]).yDomain, 0...5000)
        XCTAssertEqual(scale([5000, -900]).yDomain, -1000...5000)
    }

    func testOnlyNegativeValuesEndAtZero() {
        XCTAssertEqual(scale([-90, -40]).yDomain, -100...0)
    }

    func testNoValuesStillHaveARange() {
        XCTAssertEqual(scale([]).yDomain, 0...1)
        XCTAssertEqual(scale([0, 0]).yDomain, 0...1)
    }

    // MARK: - Gridlines

    func testGridlinesAreAtRoundedAmounts() {
        XCTAssertEqual(scale([1000]).yTicks, [0, 250, 500, 750, 1000])
        XCTAssertEqual(scale([2500]).yTicks, [0, 1000, 2000])
        XCTAssertEqual(scale([5000]).yTicks, [0, 2000, 4000])
        XCTAssertEqual(scale([10_000]).yTicks, [0, 2500, 5000, 7500, 10_000])
    }

    func testGridlinesIncludeZeroBelowAndAboveIt() {
        XCTAssertEqual(scale([-700, 900]).yTicks, [-1000, -500, 0, 500, 1000])
        XCTAssertEqual(scale([4800, -900]).yTicks, [0, 2000, 4000])
    }

    func testEmptyChartHasNoRepeatedLabels() {
        XCTAssertEqual(scale([]).yTicks, [0, 0.5, 1])
    }

    // MARK: - Positions

    func testBucketsRunFromPaddingToPadding() {
        let sut = scale([1], bucketCount: 3)
        XCTAssertEqual(sut.x(ofBucket: 1, width: 100, padding: 10), 10)
        XCTAssertEqual(sut.x(ofBucket: 2, width: 100, padding: 10), 50)
        XCTAssertEqual(sut.x(ofBucket: 3, width: 100, padding: 10), 90)
    }

    func testSingleBucketIsCentered() {
        XCTAssertEqual(scale([1], bucketCount: 1).x(ofBucket: 1, width: 100, padding: 10), 50)
    }

    func testValuesRunFromTheTopDown() {
        let sut = scale([-700, 900])
        XCTAssertEqual(sut.y(of: 1000, height: 200), 0)
        XCTAssertEqual(sut.y(of: 0, height: 200), 100)
        XCTAssertEqual(sut.y(of: -1000, height: 200), 200)
    }
}

// MARK: - Private Methods

private extension TrendsChartScaleTests {
    func scale(
        _ values: [Double],
        bucketCount: Int = 12
    ) -> TrendsChartScale {
        TrendsChartScale(values: values, bucketCount: bucketCount)
    }
}
