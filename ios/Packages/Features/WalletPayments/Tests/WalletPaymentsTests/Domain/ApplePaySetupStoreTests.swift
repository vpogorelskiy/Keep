import TestSupport
import XCTest
@testable import WalletPayments

@MainActor
final class ApplePaySetupStoreTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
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

    func testUpdates_streamTheCurrentProgressThenChangesOnly() async {
        let progress = StreamRecorder(sut.progressUpdates())
        await waitUntil { progress.values.count == 1 }

        sut.record(.shortcutTested, at: day(1))
        sut.record(.shortcutTested, at: day(2))

        await waitUntil { progress.values.count == 2 }
        progress.stop()
        XCTAssertEqual(progress.values, [ApplePaySetupProgress(), ApplePaySetupProgress(shortcutTestedAt: day(1))])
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
