import Analytics
import CoreUtilities
import Foundation
import UsageReporting
import XCTest

/// What reaches Firebase, and when, for each answer to "Share usage statistics" (ADR 0050, 0093).
final class AndroidAnalyticsServiceTests: XCTestCase {
    // MARK: - Without consent

    func testBeforeAnyAnswer_NothingReachesFirebase() {
        let (sut, sdk) = makeSUT()

        sut.track(event)
        sut.recordError(SecretError(), metadata: [:])

        XCTAssertEqual(sdk.calls, [])
    }

    func testCollectionOffAtLaunch_NeverStartsFirebase() {
        let (sut, sdk) = makeSUT()

        sut.setCollectionEnabled(false)
        sut.track(event)
        sut.recordError(SecretError(), metadata: [:])

        XCTAssertEqual(sdk.calls, [.deleteStoredData], "what an earlier launch left behind goes, nothing else happens")
    }

    @MainActor
    func testConsentController_NotAskedAndNotNow_NeverStartFirebase() {
        let (sut, sdk) = makeSUT()
        let consent = AnalyticsConsentController(deps: ConsentDeps(storage: MemoryStorage(), analyticsService: sut))

        consent.start()
        sut.track(event)
        consent.choose(shared: false)
        sut.track(event)

        XCTAssertEqual(sdk.calls, [.deleteStoredData, .deleteStoredData], "only what an earlier launch left is touched")
    }

    // MARK: - Share

    func testShare_StartsFirebaseThenTurnsCollectionOn() {
        let (sut, sdk) = makeSUT()

        sut.setCollectionEnabled(true)

        XCTAssertEqual(sdk.calls, [.start, .collection(true)])
    }

    func testAfterShare_EventsKeepTheirNameAndParameters() {
        let (sut, sdk) = makeShared()

        sut.track(event)

        XCTAssertEqual(sdk.calls, [.event("screen_view", ["screen_name": "home"])])
    }

    func testAnError_SendsOnlyDomainCodeAndMetadata() {
        let (sut, sdk) = makeShared()

        sut.recordError(SecretError(), metadata: ["layer": "local_store"])

        XCTAssertEqual(
            sdk.calls,
            [.error(ErrorReport(domain: "Test.Secret", code: 7, metadata: ["layer": "local_store"]))]
        )
        XCTAssertFalse("\(sdk.calls)".contains("Rent"))
    }

    @MainActor
    func testConsentController_StoredShare_StartsFirebaseAtLaunch() {
        let (sut, sdk) = makeSUT()
        let storage = MemoryStorage()
        storage.values["analytics.consent"] = "shared"

        AnalyticsConsentController(deps: ConsentDeps(storage: storage, analyticsService: sut)).start()

        XCTAssertEqual(sdk.calls, [.start, .collection(true)])
    }

    // MARK: - Turning it off and on again

    func testTurningOff_StopsAndDiscardsWhatWasNotSent() {
        let (sut, sdk) = makeShared()

        sut.setCollectionEnabled(false)
        sut.track(event)
        sut.recordError(SecretError(), metadata: [:])

        XCTAssertEqual(sdk.calls, [.collection(false), .discardUnsentData])
    }

    func testSharingAgain_DoesNotStartFirebaseTwice() {
        let (sut, sdk) = makeShared()
        sut.setCollectionEnabled(false)
        sdk.forgetCalls()

        sut.setCollectionEnabled(true)
        sut.track(event)

        XCTAssertEqual(sdk.calls, [.collection(true), .event("screen_view", ["screen_name": "home"])])
    }

    // MARK: - Failures

    func testNoConfiguration_ShareChangesNothing() {
        let (sut, sdk) = makeSUT()
        sdk.hasConfiguration = false

        sut.setCollectionEnabled(true)
        sut.track(event)

        XCTAssertEqual(sdk.calls, [])
    }

    func testFailedStart_SendsNothingAndIsTriedAgain() {
        let (sut, sdk) = makeSUT()
        sdk.failing = { $0 == .start }

        sut.setCollectionEnabled(true)
        sut.track(event)
        XCTAssertEqual(sdk.calls, [.start])

        sdk.failing = { _ in false }
        sut.setCollectionEnabled(true)
        XCTAssertEqual(sdk.calls, [.start, .start, .collection(true)])
    }

    func testCollectionThatCannotBeTurnedOn_SendsNothing() {
        let (sut, sdk) = makeSUT()
        sdk.failing = { $0 == .collection(true) }

        sut.setCollectionEnabled(true)
        sut.track(event)
        XCTAssertEqual(sdk.calls, [.start, .collection(true)])

        sdk.forgetCalls()
        sut.setCollectionEnabled(false)
        XCTAssertEqual(sdk.calls, [.collection(false), .discardUnsentData], "Firebase runs, so it has to be stopped")
    }

    func testFailureWhileTurningOff_StillDiscardsAndStops() {
        let (sut, sdk) = makeShared()
        sdk.failing = { $0 == .collection(false) }

        sut.setCollectionEnabled(false)
        sut.track(event)

        XCTAssertEqual(sdk.calls, [.collection(false), .discardUnsentData])
    }

    func testDataThatCannotBeDiscarded_IsDiscardedBeforeSharingAgain() {
        let (sut, sdk) = makeShared()
        sdk.failing = { $0 == .discardUnsentData }
        sut.setCollectionEnabled(false)
        sut.track(event)
        XCTAssertEqual(sdk.calls, [.collection(false), .discardUnsentData])

        sdk.forgetCalls()
        sut.setCollectionEnabled(true)
        sut.track(event)
        XCTAssertEqual(sdk.calls, [.discardUnsentData], "it stays off while old data would be sent")

        sdk.forgetCalls()
        sdk.failing = { _ in false }
        sut.setCollectionEnabled(true)
        XCTAssertEqual(sdk.calls, [.discardUnsentData, .collection(true)])
    }

    func testFilesThatCannotBeDeleted_AreDeletedBeforeFirebaseStarts() {
        let (sut, sdk) = makeSUT()
        sdk.failing = { $0 == .deleteStoredData }
        sut.setCollectionEnabled(false)
        sut.setCollectionEnabled(true)
        XCTAssertEqual(sdk.calls, [.deleteStoredData, .deleteStoredData])

        sdk.forgetCalls()
        sdk.failing = { _ in false }
        sut.setCollectionEnabled(true)
        XCTAssertEqual(sdk.calls, [.deleteStoredData, .start, .collection(true)])
    }

    func testEventOrErrorThatFails_IsNotReportedAndTheNextOneIsSent() {
        let (sut, sdk) = makeShared()
        let error = FakeReportingSDK.Call.error(ErrorReport(domain: "Test.Secret", code: 7, metadata: [:]))
        let sent = FakeReportingSDK.Call.event("screen_view", ["screen_name": "home"])
        sdk.failing = { _ in true }
        sut.track(event)
        sut.recordError(SecretError(), metadata: [:])
        XCTAssertEqual(sdk.calls, [sent, error])

        sdk.failing = { _ in false }
        sut.track(event)
        XCTAssertEqual(sdk.calls, [sent, error, sent])
    }

    // MARK: - Private Variables

    private let event = AnalyticsEvent(name: "screen_view", parameters: ["screen_name": "home"])
}

// MARK: - Private Methods

private extension AndroidAnalyticsServiceTests {
    func makeSUT() -> (AndroidAnalyticsService, FakeReportingSDK) {
        let sdk = FakeReportingSDK()
        return (AndroidAnalyticsService(sdk: sdk), sdk)
    }

    /// After Share, without the calls it made.
    func makeShared() -> (AndroidAnalyticsService, FakeReportingSDK) {
        let (sut, sdk) = makeSUT()
        sut.setCollectionEnabled(true)
        sdk.forgetCalls()
        return (sut, sdk)
    }
}

// MARK: - Helpers

private struct SecretError: CustomNSError, LocalizedError {
    static let errorDomain = "Test.Secret"
    let errorCode = 7
    let errorDescription: String? = "Rent 1200"
    let errorUserInfo: [String: Any] = [NSLocalizedDescriptionKey: "Rent 1200"]
}

private struct ConsentDeps: AnalyticsConsentControllerDeps {
    let storage: UserDefaultsStorageProtocol
    let analyticsService: any AnalyticsService
}

private final class MemoryStorage: UserDefaultsStorageProtocol, @unchecked Sendable {
    var values: [String: Any] = [:]

    func value<T>(forKey key: String) -> T? { values[key] as? T }
    func set<T>(_ value: T?, forKey key: String) { values[key] = value }
    func remove(forKey key: String) { values[key] = nil }
}
