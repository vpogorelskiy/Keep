@testable import SharedAccess
import Foundation
import StorageApi
import XCTest

/// Every incoming-file case, decided from what iCloud and the file report. Never a merge.
final class IncomingFileClassifierTests: XCTestCase {
    private let localData = LocalDataImpact(transactions: 124, accounts: 6)
    private let alex = PersonNameComponents(givenName: "Alex")

    func testUnreadableFile_IsUnreadable() {
        let result = classify(facts(content: .unreadable))

        XCTAssertEqual(result, .unreadable(spaceName: "Family space"))
    }

    func testNewerFormat_AsksToUpdate() {
        let result = classify(facts(isShared: true, role: .participant, content: .newerFormat))

        XCTAssertEqual(result, .newerFormat(spaceName: "Family space"))
    }

    func testTheLinkedFile_IsAlreadyActive() {
        let result = classify(facts(isActiveFile: true, isInICloud: true, isShared: true), linked: "Family space")

        XCTAssertEqual(result, .alreadyActive(spaceName: "Family space"))
    }

    func testSharedFile_SharingOff_Joins() {
        let result = classify(facts(isInICloud: true, isShared: true, role: .participant, owner: alex, permission: .canEdit))

        XCTAssertEqual(result, .join(space(owner: alex), impact: localData))
    }

    func testOwnSharedFileOnAnotherDevice_UsesItOnThisIPhone() {
        let result = classify(facts(isInICloud: true, isShared: true, role: .owner, owner: alex))

        XCTAssertEqual(result, .useSharedAsOwner(space(owner: nil), impact: localData))
    }

    func testSharedFile_UnknownRole_JoinsAsParticipant() {
        let result = classify(facts(isInICloud: true, isShared: true))

        XCTAssertEqual(result, .join(space(owner: nil), impact: localData))
    }

    func testSharedFile_SharingOn_Switches() {
        let result = classify(facts(isInICloud: true, isShared: true, role: .participant, owner: alex), linked: "Trip")

        XCTAssertEqual(result, .switchShared(space(owner: alex), currentSpaceName: "Trip"))
    }

    func testOwnUnsharedICloudFile_UsesTheFile() {
        let result = classify(facts(isInICloud: true))

        XCTAssertEqual(result, .useOwnFile(space(owner: nil), impact: localData))
    }

    func testPlainCopy_OpensACopy() {
        let result = classify(facts())

        XCTAssertEqual(result, .copy(space(owner: nil), impact: localData, leavesSharedSpace: nil))
    }

    func testPlainCopy_SharingOn_SaysWhichSharedSpaceItLeaves() {
        let result = classify(facts(), linked: "Trip")

        XCTAssertEqual(result, .copy(space(owner: nil), impact: localData, leavesSharedSpace: "Trip"))
    }

    func testViewOnlyShare_CantBeJoined() {
        let viewOnly = facts(isInICloud: true, isShared: true, role: .participant, owner: alex, permission: .viewOnly)

        XCTAssertEqual(classify(viewOnly), .viewOnlyShare(space(owner: alex), impact: localData))
    }

    func testUnknownPermission_IsTreatedAsEditable() {
        let result = classify(facts(isInICloud: true, isShared: true, role: .participant, owner: alex, permission: nil))

        XCTAssertEqual(result, .join(space(owner: alex), impact: localData))
    }

    func testViewOnlyShare_RoleNotReportedYet_IsStillViewOnly() {
        let result = classify(facts(isInICloud: true, isShared: true, role: nil, owner: alex, permission: .viewOnly))

        XCTAssertEqual(result, .viewOnlyShare(space(owner: alex), impact: localData))
    }

    func testCountsNotReadable_StillWarnsWithoutNumbers() {
        let result = IncomingFileClassifier.classify(facts(), linkedSpaceName: nil, localData: .unknown)

        XCTAssertEqual(result, .copy(space(owner: nil), impact: .unknown, leavesSharedSpace: nil))
    }

    func testUnreadableAndNewerFormat_WinOverEverythingElse() {
        XCTAssertEqual(
            classify(facts(isActiveFile: true, isInICloud: true, isShared: true, content: .newerFormat)),
            .newerFormat(spaceName: "Family space")
        )
        XCTAssertEqual(
            classify(facts(isInICloud: true, isShared: true, role: .participant, permission: .viewOnly, content: .unreadable)),
            .unreadable(spaceName: "Family space")
        )
    }

    func testEmptyLocalSpace_HasNoReplacementWarning() {
        let result = IncomingFileClassifier.classify(
            facts(),
            linkedSpaceName: nil,
            localData: LocalDataImpact(transactions: 0, accounts: 2)
        )

        XCTAssertEqual(result, .copy(space(owner: nil), impact: nil, leavesSharedSpace: nil))
    }
}

// MARK: - Private Methods

private extension IncomingFileClassifierTests {
    var url: URL { URL(fileURLWithPath: "/tmp/Family space.keep") }

    func classify(_ facts: SpaceFileFacts, linked: String? = nil) -> IncomingFileCase {
        IncomingFileClassifier.classify(facts, linkedSpaceName: linked, localData: localData)
    }

    func space(owner: PersonNameComponents?) -> IncomingSpace {
        IncomingSpace(url: url, name: "Family space", ownerName: owner, modificationDate: nil)
    }

    func facts(
        isActiveFile: Bool = false,
        isInICloud: Bool = false,
        isShared: Bool = false,
        role: SharedFileRole? = nil,
        owner: PersonNameComponents? = nil,
        permission: SharedFilePermission? = nil,
        content: SpaceFileContent = .readable
    ) -> SpaceFileFacts {
        SpaceFileFacts(
            url: url,
            spaceName: "Family space",
            isActiveFile: isActiveFile,
            isInICloud: isInICloud,
            isShared: isShared,
            role: role,
            ownerName: owner,
            permission: permission,
            modificationDate: nil,
            content: content
        )
    }
}
