import XCTest
@testable import Transactions

@MainActor
extension XCTestCase {
    /// Runs the sheet's `.task` until the test ends, or until the returned task is cancelled (the sheet
    /// covered by a pushed picker).
    @discardableResult
    func start(_ sut: AddTransactionSheetViewModel) -> Task<Void, Never> {
        let task = Task { await sut.start() }
        addTeardownBlock { task.cancel() }
        return task
    }
}
