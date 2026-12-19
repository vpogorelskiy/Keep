import CoreUI
import XCTest

/// Settings › Shared access and the sheets for files opened from outside the app. iCloud facts come
/// from `--ui-shared-access-case`; what each case means is covered by `IncomingFileClassifierTests`.
final class SharedAccessUITests: BaseUITest {
    // MARK: - Public Variables

    override var extraLaunchArguments: [String] {
        guard let previewCase = Self.previewCases[testMethodName] else { return [] }
        return [AppLaunchArguments.sharedAccessCase, previewCase]
    }

    // MARK: - Shared access screen

    func testNotSetUp_ShareSpaceAsksForTheNameFirst() {
        openSharedAccess()
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.joinSpace).exists)

        tapElement(UITestIdentifiers.SharedAccess.shareSpace)

        let nameField = waitFor(UITestIdentifiers.SharedAccess.spaceNameField)
        XCTAssertEqual(nameField.value as? String, "Budget")
        tapElement(UITestIdentifiers.SharedAccess.clearName)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.SharedAccess.clearName))
        XCTAssertEqual(nameField.placeholderValue, "Budget")
        nameField.tap()
        nameField.typeText("Trip")
        XCTAssertEqual(nameField.value as? String, "Trip")
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.clearName).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.share).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.chooseLocation).exists)
        tapElement(UITestIdentifiers.SharedAccess.closeSheet)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.SharedAccess.spaceNameField))
    }

    func testOwner_LeaveAsksToConfirmAndPointsToFiles() {
        openSharedAccess()
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.statusCard).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.invitePeople).exists)

        tapElement(UITestIdentifiers.SharedAccess.leave)

        XCTAssertEqual(waitFor(UITestIdentifiers.SharedAccess.confirmStop).label, "Leave")
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.confirmShowInFiles).exists)
        tapElement(UITestIdentifiers.SharedAccess.closeSheet)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.SharedAccess.confirmStop))
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.statusCard).exists)
    }

    /// An own file iCloud reports as not shared looks like a shared one: 1.0 doesn't show iCloud's
    /// sharing status.
    func testOwnerNotShared_OffersLeaveLikeASharedFile() {
        openSharedAccess()
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.statusCard).exists)

        tapElement(UITestIdentifiers.SharedAccess.leave)

        XCTAssertEqual(waitFor(UITestIdentifiers.SharedAccess.confirmStop).label, "Leave")
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.confirmShowInFiles).exists)
        tapElement(UITestIdentifiers.SharedAccess.closeSheet)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.SharedAccess.confirmStop))
    }

    func testParticipant_LeaveAsksToConfirm() {
        openSharedAccess()

        tapElement(UITestIdentifiers.SharedAccess.leave)

        XCTAssertEqual(waitFor(UITestIdentifiers.SharedAccess.confirmStop).label, "Leave")
        XCTAssertFalse(app.descendants(matching: .any)[UITestIdentifiers.SharedAccess.confirmShowInFiles].exists)
        tapElement(UITestIdentifiers.SharedAccess.closeSheet)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.SharedAccess.confirmStop))
    }

    // MARK: - Incoming files

    func testJoinSheet_ShowsAndCloses() {
        XCTAssertEqual(waitFor(UITestIdentifiers.IncomingFile.primary, timeout: 15).label, "Join")

        closeIncomingFileSheet()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.IncomingFile.primary))
    }

    func testCopySheet_OffersReplaceWithCopy() {
        XCTAssertEqual(waitFor(UITestIdentifiers.IncomingFile.primary, timeout: 15).label, "Replace with Copy")

        closeIncomingFileSheet()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.IncomingFile.primary))
    }

    func testViewOnlySheet_OffersOnlyACopy() {
        XCTAssertEqual(waitFor(UITestIdentifiers.IncomingFile.primary, timeout: 15).label, "Open a Copy")
        XCTAssertFalse(element(UITestIdentifiers.IncomingFile.secondary).exists)
    }

    // MARK: - Private Variables

    private static let previewCases: [String: String] = [
        "testOwner_LeaveAsksToConfirmAndPointsToFiles": "activeOwner",
        "testOwnerNotShared_OffersLeaveLikeASharedFile": "activeNotShared",
        "testParticipant_LeaveAsksToConfirm": "activeParticipant",
        "testJoinSheet_ShowsAndCloses": "join",
        "testCopySheet_OffersReplaceWithCopy": "openCopy",
        "testViewOnlySheet_OffersOnlyACopy": "viewOnlyShare"
    ]
}

// MARK: - Private Methods

private extension SharedAccessUITests {
    /// An element tap waits for the sheet to finish sliding in; a coordinate tap could land below the ✕.
    func closeIncomingFileSheet() {
        waitFor(UITestIdentifiers.IncomingFile.close).tap()
    }

    func openSharedAccess() {
        openSettingsDestination(UITestIdentifiers.Settings.sharingRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.screen).exists)
    }
}
