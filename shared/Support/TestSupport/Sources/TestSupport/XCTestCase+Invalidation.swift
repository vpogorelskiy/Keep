import Observation
import XCTest

public extension XCTestCase {
    /// An expectation that is fulfilled when something `read` reads through Observation changes.
    ///
    /// Use it for state a view follows: polling the value passes even when no view would redraw.
    @MainActor
    func invalidation(
        of description: String,
        _ read: () -> Void
    ) -> XCTestExpectation {
        let invalidated = expectation(description: "\(description) is invalidated")
        withObservationTracking(read) { invalidated.fulfill() }
        return invalidated
    }
}
