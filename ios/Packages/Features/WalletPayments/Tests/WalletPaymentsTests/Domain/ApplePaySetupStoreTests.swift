import Combine
import XCTest
@testable import WalletPayments

final class ApplePaySetupStoreTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        defaults = MockUserDefaultsStorage()
        sut = ApplePaySetupStore(userDefaults: defaults)
    }

    // MARK: - Tests

    func testNewStore_hasNoStepDone() {
        XCTAssertEqual(sut.progress, ApplePaySetupProgress())
    }

    func testRecord_keepsTheFirstDateOfEachStep() {
        sut.record(.shortcutAdded, at: day(1))
        sut.record(.automationOpened, at: day(2))
        sut.record(.shortcutTested, at: day(3))
        sut.record(.firstPayment, at: day(4))
        sut.record(.shortcutAdded, at: day(5))

        XCTAssertEqual(sut.progress, ApplePaySetupProgress(
            shortcutAddedAt: day(1),
            shortcutTestedAt: day(3),
            automationOpenedAt: day(2),
            firstPaymentAt: day(4)
        ))
    }

    func testProgress_survivesANewStore() {
        sut.record(.shortcutTested, at: day(1))

        XCTAssertEqual(ApplePaySetupStore(userDefaults: defaults).progress.shortcutTestedAt, day(1))
    }

    func testPublisher_emitsTheCurrentProgressThenChangesOnly() {
        var received: [ApplePaySetupProgress] = []
        let subscription = sut.progressPublisher.sink { received.append($0) }
        defer { subscription.cancel() }

        sut.record(.shortcutTested, at: day(1))
        sut.record(.shortcutTested, at: day(2))

        XCTAssertEqual(received, [ApplePaySetupProgress(), ApplePaySetupProgress(shortcutTestedAt: day(1))])
    }

    func testUnreadableStoredData_startsOver() {
        defaults.set(Data("not json".utf8), forKey: "walletPayments.setup")

        XCTAssertEqual(sut.progress, ApplePaySetupProgress())
        sut.record(.firstPayment, at: day(1))
        XCTAssertEqual(sut.progress.firstPaymentAt, day(1))
    }

    // MARK: - Private Variables

    private var defaults: MockUserDefaultsStorage!
    private var sut: ApplePaySetupStore!
}

// MARK: - Private Methods

private extension ApplePaySetupStoreTests {
    func day(_ number: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(number) * 86_400)
    }
}
