import FactoryKit
import Recurring
import RecurringApi
import XCTest
@testable import Integration

/// The recurring registrations in `Container+Recurring`: the generator must stay one runner,
/// so its runs (each with its reconcile) are serialized and no occurrence is created twice.
@MainActor
final class RecurringRegistrationsTests: XCTestCase {
    override func tearDown() {
        Container.shared.reset()
        super.tearDown()
    }

    func testOccurrencesRunner_isOneInstance() {
        let first = Container.shared.recurringOccurrencesRunner()
        let second = Container.shared.recurringOccurrencesRunner()

        XCTAssertTrue(first === second, "a second runner wouldn't be serialized with the first")
    }

    func testGenerateRecurringOccurrencesUseCase_isTheRunner() {
        let runner = Container.shared.recurringOccurrencesRunner()
        let generator = Container.shared.generateRecurringOccurrencesUseCase()

        XCTAssertTrue((generator as AnyObject) === runner)
    }

    func testRecurringRegistrations_resolve() {
        XCTAssertTrue(Container.shared.saveTransactionWithRepeatUseCase() is SaveTransactionWithRepeatUseCaseImpl)
        XCTAssertTrue(Container.shared.recurringViewsFactory() is RecurringViewsFactoryImpl)
    }
}
