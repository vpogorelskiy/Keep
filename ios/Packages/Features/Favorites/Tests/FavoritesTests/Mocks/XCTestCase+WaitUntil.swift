import Foundation
import XCTest

extension XCTestCase {
    /// Polls `condition` until it holds or `timeout` passes, for state the view model updates
    /// asynchronously (Combine sinks on the main queue, fire-and-forget `Task`s).
    @MainActor
    func waitUntil(
        timeout: TimeInterval = 2,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertTrue(condition(), "Condition not met within \(timeout)s", file: file, line: line)
    }
}
