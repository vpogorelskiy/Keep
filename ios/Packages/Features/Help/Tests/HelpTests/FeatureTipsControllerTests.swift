import Analytics
import HelpApi
import TipKit
import XCTest
@testable import Help

/// TipKit setup at launch and the mapping of reported actions to TipKit calls.
@MainActor
final class FeatureTipsControllerTests: XCTestCase {
    // MARK: - Start

    func testStart_NormalLaunch_OnlyConfigures() {
        let (sut, client, _) = makeSUT()

        sut.start()

        XCTAssertEqual(client.calls, [.configure])
    }

    func testStart_Twice_ConfiguresOnce() {
        let (sut, client, _) = makeSUT()

        sut.start()
        sut.start()

        XCTAssertEqual(client.calls, [.configure])
    }

    func testStart_UITestLaunch_HidesTipsBeforeConfiguring() {
        let (sut, client, _) = makeSUT(isUITesting: true)

        sut.start()

        XCTAssertEqual(client.calls, [.hideAllTipsForTesting, .configure])
    }

    func testStart_ResetStorage_ResetsBeforeTheTestingOverride() {
        let (sut, client, _) = makeSUT(isUITesting: true, resetsStorage: true)

        sut.start()

        XCTAssertEqual(client.calls, [.resetDatastore, .hideAllTipsForTesting, .configure])
    }

    func testStart_ShowAllTips_ShowsEveryTip() {
        let (sut, client, _) = makeSUT(isUITesting: true, showTipsValue: "all")

        sut.start()

        XCTAssertEqual(client.calls, [.showAllTipsForTesting, .configure])
    }

    func testStart_ShowNamedTips_ShowsThoseTips() {
        let (sut, client, _) = makeSUT(isUITesting: true, showTipsValue: "hold-to-speak,split-receipt")

        sut.start()

        XCTAssertEqual(client.calls, [.showTipsForTesting([.holdToSpeak, .splitReceipt]), .configure])
    }

    func testStart_TestArgumentsWithoutUITesting_AreIgnored() {
        let (sut, client, _) = makeSUT(resetsStorage: true, showTipsValue: "all")

        sut.start()

        XCTAssertEqual(client.calls, [.configure])
    }

    func testStart_ConfigureFails_TracksTheError() {
        let (sut, client, analytics) = makeSUT()
        client.configureFails = true

        sut.start()

        XCTAssertEqual(client.calls, [.configure])
        XCTAssertEqual(analytics.recordedErrors.count, 1)
        XCTAssertEqual(analytics.events.map(\.name), ["error_occurred"])
    }

    func testStart_ResetFails_StillConfigures() {
        let (sut, client, analytics) = makeSUT(isUITesting: true, resetsStorage: true)
        client.resetFails = true

        sut.start()

        XCTAssertEqual(client.calls, [.resetDatastore, .hideAllTipsForTesting, .configure])
        XCTAssertTrue(analytics.recordedErrors.isEmpty)
    }

    // MARK: - Reported actions

    func testTransactionSaved_DonatesTheEvent() {
        let (sut, client, _) = makeSUT()

        sut.report(.transactionSaved)

        XCTAssertEqual(client.calls, [.donate(eventID: FeatureTipRuleEvents.transactionSaved.id)])
    }

    func testVoiceInputOpened_InvalidatesHoldToSpeak() {
        let (sut, client, _) = makeSUT()

        sut.report(.voiceInputOpened)

        XCTAssertEqual(client.calls, [.invalidate(.holdToSpeak, previewID: nil)])
    }

    func testSplitSaved_InvalidatesSplitReceipt() {
        let (sut, client, _) = makeSUT()

        sut.report(.splitSaved)

        XCTAssertEqual(client.calls, [.invalidate(.splitReceipt, previewID: nil)])
    }

    // MARK: - Previews (Settings › Developer)

    func testPreview_StartsTheSplitPreviewAtOnce() {
        let (sut, _, _, previews) = makeSUTWithPreviews()

        sut.previewOnNextTrigger()

        XCTAssertNotNil(previews.previewIDs[.splitReceipt], "Its anchor appears only with Add Transaction")
        XCTAssertNil(previews.previewIDs[.holdToSpeak], "The + is on screen; it waits for a save")
    }

    func testPreview_NextSave_StartsTheHoldToSpeakPreviewAndStillDonates() {
        let (sut, client, _, previews) = makeSUTWithPreviews()
        sut.previewOnNextTrigger()

        sut.report(.transactionSaved)

        XCTAssertNotNil(previews.previewIDs[.holdToSpeak])
        XCTAssertEqual(client.calls, [.donate(eventID: FeatureTipRuleEvents.transactionSaved.id)])
    }

    func testPreview_LaterSaves_KeepTheSameHoldToSpeakPreview() {
        let (sut, _, _, previews) = makeSUTWithPreviews()
        sut.previewOnNextTrigger()
        sut.report(.transactionSaved)
        let previewID = previews.previewIDs[.holdToSpeak]

        sut.report(.transactionSaved)

        XCTAssertEqual(previews.previewIDs[.holdToSpeak], previewID, "A new preview would show the tip again")
    }

    func testSave_WithoutPreview_StartsNone() {
        let (sut, _, _, previews) = makeSUTWithPreviews()

        sut.report(.transactionSaved)

        XCTAssertTrue(previews.previewIDs.isEmpty)
    }

    func testPreviewAgain_StartsANewSplitPreview() {
        let (sut, _, _, previews) = makeSUTWithPreviews()
        sut.previewOnNextTrigger()
        let first = previews.previewIDs[.splitReceipt]

        sut.previewOnNextTrigger()

        XCTAssertNotEqual(previews.previewIDs[.splitReceipt], first, "A dismissed preview's id stays dismissed")
    }

    func testSplitSaved_DuringAPreview_InvalidatesTheTipAndThePreview() {
        let (sut, client, _, previews) = makeSUTWithPreviews()
        sut.previewOnNextTrigger()
        let previewID = previews.previewIDs[.splitReceipt]

        sut.report(.splitSaved)

        XCTAssertEqual(client.calls, [
            .invalidate(.splitReceipt, previewID: nil),
            .invalidate(.splitReceipt, previewID: previewID)
        ])
    }
}

// MARK: - Private Methods

private extension FeatureTipsControllerTests {
    func makeSUT(
        isUITesting: Bool = false,
        resetsStorage: Bool = false,
        showTipsValue: String? = nil
    ) -> (FeatureTipsController, MockTipKitClient, MockAnalyticsService) {
        let client = MockTipKitClient()
        let analytics = MockAnalyticsService()
        let sut = FeatureTipsController(
            deps: TestDeps(tipKitClient: client, analytics: analytics, tipPreviews: FeatureTipPreviews()),
            launchOptions: FeatureTipsLaunchOptions(
                isUITesting: isUITesting,
                resetsStorage: resetsStorage,
                showTipsValue: showTipsValue
            )
        )
        return (sut, client, analytics)
    }

    func makeSUTWithPreviews() -> (FeatureTipsController, MockTipKitClient, MockAnalyticsService, FeatureTipPreviews) {
        let client = MockTipKitClient()
        let analytics = MockAnalyticsService()
        let previews = FeatureTipPreviews()
        let sut = FeatureTipsController(
            deps: TestDeps(tipKitClient: client, analytics: analytics, tipPreviews: previews),
            launchOptions: FeatureTipsLaunchOptions(
                isUITesting: false,
                resetsStorage: false,
                showTipsValue: nil
            )
        )
        return (sut, client, analytics, previews)
    }
}

private struct TestDeps: FeatureTipsControllerDeps {
    let tipKitClient: any TipKitClient
    let analytics: any AnalyticsService
    let tipPreviews: FeatureTipPreviews
}
