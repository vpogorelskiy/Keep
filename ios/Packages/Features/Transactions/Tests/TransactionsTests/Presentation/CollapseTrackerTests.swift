import Observation
import XCTest
@testable import Transactions

@MainActor
final class CollapseTrackerTests: XCTestCase {
    /// A 150pt card 60pt below the top of the list (period switcher above it).
    private let card = CGRect(x: 16, y: 60, width: 370, height: 150)

    func testAtRest_ProgressIsZero() {
        let sut = CollapseTracker()
        sut.cardFrame = card
        sut.scrollOffset = 0

        XCTAssertEqual(sut.progress, 0)
    }

    func testScrollingBeforeTheCardReachesTheBar_StaysZero() {
        let sut = CollapseTracker()
        sut.cardFrame = card
        sut.scrollOffset = 50

        XCTAssertEqual(sut.progress, 0)
    }

    func testCardUnderTheBar_ProgressFollowsTheOffset() {
        let sut = CollapseTracker()
        sut.cardFrame = card
        // Half of the 75% collapse distance (112.5pt) past the card's top.
        sut.scrollOffset = 60 + 56.25

        XCTAssertEqual(sut.progress, 0.5)
    }

    func testCardFullyUnderTheBar_ProgressIsOne() {
        let sut = CollapseTracker()
        sut.cardFrame = card
        sut.scrollOffset = 400

        XCTAssertEqual(sut.progress, 1)
    }

    func testHeaderRowScrolledAway_ProgressIsOne() {
        let sut = CollapseTracker()
        sut.cardFrame = card
        sut.scrollOffset = 0
        sut.isHeaderVisible = false

        XCTAssertEqual(sut.progress, 1)
    }

    func testIOS17Fallback_UsesTheCardsRestingPosition() {
        let sut = CollapseTracker()
        sut.cardFrame = card
        // No scroll offset (iOS 17): the first global reading is the resting position.
        sut.cardGlobalMinYChanged(250)
        XCTAssertEqual(sut.progress, 0)

        sut.cardGlobalMinYChanged(250 - 60 - 112.5)
        XCTAssertEqual(sut.progress, 1)
    }

    func testSmallScrollChanges_DoNotRepublish() {
        let sut = CollapseTracker()
        sut.cardFrame = card
        sut.scrollOffset = 0
        let published = expectation(description: "progress written")
        published.isInverted = true
        withObservationTracking {
            _ = sut.progress
        } onChange: {
            published.fulfill()
        }

        // Scrolling that keeps the card fully visible leaves the rounded progress at 0.
        for offset in stride(from: 0.0, through: 55.0, by: 0.5) {
            sut.scrollOffset = offset
        }

        wait(for: [published], timeout: 0)
    }
}
