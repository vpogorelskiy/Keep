#if USE_MOCK_IAP
import MonetizationApi
import XCTest
@testable import Monetization

/// The mock of Debug builds and UI tests: tips follow the build unless the launch outcome turns them off.
@MainActor
final class MockDonationServiceTests: XCTestCase {
    func testTipsOnInTheBuild_NoOutcome_IsAvailable() {
        XCTAssertTrue(makeSUT(outcome: nil, isEnabledInBuild: true).isAvailable)
    }

    func testOutcomeOff_IsUnavailable() {
        XCTAssertFalse(makeSUT(outcome: .off, isEnabledInBuild: true).isAvailable)
    }

    /// The other outcomes are about the store, not the build: Support Keep still shows.
    func testStoreOutcomes_StayAvailable() {
        XCTAssertTrue(makeSUT(outcome: .unavailable, isEnabledInBuild: true).isAvailable)
        XCTAssertTrue(makeSUT(outcome: .failed, isEnabledInBuild: true).isAvailable)
    }

    func testTipsOffInTheBuild_IsUnavailable() {
        XCTAssertFalse(makeSUT(outcome: nil, isEnabledInBuild: false).isAvailable)
    }
}

// MARK: - Private Methods

private extension MockDonationServiceTests {
    func makeSUT(
        outcome: MockDonationOutcome?,
        isEnabledInBuild: Bool
    ) -> MockDonationService {
        MockDonationService(
            userDefaults: InMemoryUserDefaults(),
            outcome: { outcome },
            delay: .zero,
            isEnabledInBuild: isEnabledInBuild
        )
    }
}
#endif
