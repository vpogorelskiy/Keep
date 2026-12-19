import Foundation
import XCTest

public extension XCTestCase {
    /// Waits until `condition` holds, checking it every few milliseconds, and fails the test if it
    /// still doesn't after `timeout`. Use it instead of a fixed `Task.sleep` before asserting on
    /// state that async work (Combine `receive(on:)`, a `Task` in an init) updates later: it returns
    /// as soon as the state is there and only fails when it never arrives.
    @MainActor
    func waitUntil(
        timeout: TimeInterval = 2,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: @MainActor () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else {
                XCTFail("Timed out after \(timeout)s waiting for the condition", file: file, line: line)
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
    }
}
