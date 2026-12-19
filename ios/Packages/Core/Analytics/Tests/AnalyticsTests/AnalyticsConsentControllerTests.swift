import CoreUtilities
import XCTest
@testable import Analytics

@MainActor
final class AnalyticsConsentControllerTests: XCTestCase {
    // MARK: - Launch

    func testNotAskedKeepsCollectionOffAtLaunch() {
        let (sut, _, analytics) = makeSUT()

        sut.start()

        XCTAssertEqual(sut.consent, .notAsked)
        XCTAssertEqual(analytics.collectionEnabledCalls, [false])
    }

    func testStoredSharedTurnsCollectionOnAtLaunch() {
        let (sut, _, analytics) = makeSUT(stored: "shared")

        sut.start()

        XCTAssertEqual(sut.consent, .shared)
        XCTAssertEqual(analytics.collectionEnabledCalls, [true])
    }

    func testStoredNotSharedKeepsCollectionOffAtLaunch() {
        let (sut, _, analytics) = makeSUT(stored: "not_shared")

        sut.start()

        XCTAssertEqual(sut.consent, .notShared)
        XCTAssertEqual(analytics.collectionEnabledCalls, [false])
    }

    func testUnknownStoredValueAsksAgainAndCollectsNothing() {
        let (sut, _, analytics) = makeSUT(stored: "maybe")

        sut.start()

        XCTAssertEqual(sut.consent, .notAsked)
        XCTAssertEqual(analytics.collectionEnabledCalls, [false])
    }

    func testStoredNotAskedRawValueCountsAsNotAsked() {
        let (sut, _, _) = makeSUT(stored: "not_asked")

        XCTAssertEqual(sut.consent, .notAsked)
    }

    func testStartAppliesOnlyOnce() {
        let (sut, _, analytics) = makeSUT(stored: "shared")

        sut.start()
        sut.start()

        XCTAssertEqual(analytics.collectionEnabledCalls, [true])
    }

    // MARK: - Choosing

    func testShareStoresTheAnswerAndTurnsCollectionOn() {
        let (sut, storage, analytics) = makeSUT()
        sut.start()

        sut.choose(shared: true)

        XCTAssertEqual(sut.consent, .shared)
        XCTAssertEqual(storage.values["analytics.consent"] as? String, "shared")
        XCTAssertEqual(analytics.collectionEnabledCalls, [false, true])
    }

    func testNotNowStoresTheAnswerAndKeepsCollectionOff() {
        let (sut, storage, analytics) = makeSUT()
        sut.start()

        sut.choose(shared: false)

        XCTAssertEqual(sut.consent, .notShared)
        XCTAssertEqual(storage.values["analytics.consent"] as? String, "not_shared")
        XCTAssertEqual(analytics.collectionEnabledCalls, [false, false])
    }

    func testTurningSharingOffAfterSharingTurnsCollectionOff() {
        let (sut, storage, analytics) = makeSUT(stored: "shared")
        sut.start()

        sut.choose(shared: false)

        XCTAssertEqual(sut.consent, .notShared)
        XCTAssertEqual(storage.values["analytics.consent"] as? String, "not_shared")
        XCTAssertEqual(analytics.collectionEnabledCalls, [true, false])
    }

    func testAnswerSurvivesARelaunch() {
        let (first, storage, _) = makeSUT()
        first.choose(shared: true)

        let analytics = SpyAnalyticsService()
        let relaunched = AnalyticsConsentController(deps: TestDeps(storage: storage, analyticsService: analytics))
        relaunched.start()

        XCTAssertEqual(relaunched.consent, .shared)
        XCTAssertEqual(analytics.collectionEnabledCalls, [true])
    }
}

// MARK: - Private Methods

private extension AnalyticsConsentControllerTests {
    func makeSUT(
        stored: String? = nil
    ) -> (AnalyticsConsentController, MockUserDefaultsStorage, SpyAnalyticsService) {
        let storage = MockUserDefaultsStorage()
        if let stored {
            storage.values["analytics.consent"] = stored
        }
        let analytics = SpyAnalyticsService()
        let sut = AnalyticsConsentController(deps: TestDeps(storage: storage, analyticsService: analytics))
        return (sut, storage, analytics)
    }
}

// MARK: - TestDeps

private struct TestDeps: AnalyticsConsentControllerDeps {
    let storage: UserDefaultsStorageProtocol
    let analyticsService: any AnalyticsService
}
