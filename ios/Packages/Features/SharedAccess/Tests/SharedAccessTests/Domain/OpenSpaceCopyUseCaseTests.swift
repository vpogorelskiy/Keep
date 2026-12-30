import Analytics
import CoreDomain
import CoreUtilities
import Foundation
@testable import SharedAccess
import StorageApi
import TestSupport
import XCTest

/// Opening a copy snapshots the data it replaces first, then deletes the previous space's
/// local-only data.
@MainActor
final class OpenSpaceCopyUseCaseTests: XCTestCase {
    private var log: [String] = []
    private var deps: ReplaceDataTestDeps!

    override func setUp() async throws {
        try await super.setUp()
        log = []
        let record: (String) -> Void = { [unowned self] in self.log.append($0) }
        deps = ReplaceDataTestDeps(log: record)
    }

    func testOpenCopy_SnapshotsBeforeReplacing_ThenDeletesTheOldSpacesLocalData() async throws {
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        // Rules go first, so a generator run between the deletes can't draft them again.
        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllDrafts", "deleteAllFavorites", "saveTags []"])
        XCTAssertTrue(deps.recorder.metadata.isEmpty)
    }

    func testOpenCopy_ForgetsTheOldSpacesRecentTags() async throws {
        deps.storage.set(["trip"], forKey: UserDefaultsKey.recentTags.rawValue)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(deps.storage.recentTags, [])
    }

    func testOpenCopy_FailedSnapshot_StopsTheReplace() async {
        deps.recovery.snapshotError = NSError(domain: "disk", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        do {
            try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))
            XCTFail("expected the snapshot to fail")
        } catch {}

        XCTAssertEqual(log, [])
    }

    func testOpenCopy_FailedOpen_KeepsTheLocalData() async {
        deps.sharing.openCopyError = NSError(domain: "icloud", code: 1)
        deps.storage.set(["trip"], forKey: UserDefaultsKey.recentTags.rawValue)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        do {
            try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))
            XCTFail("expected the open to fail")
        } catch {}

        XCTAssertEqual(log, ["snapshot"])
        XCTAssertEqual(deps.storage.recentTags, ["trip"])
    }

    func testOpenCopy_DraftDeleteFails_OpenStillSucceeds() async throws {
        deps.drafts.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllFavorites", "saveTags []"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "transaction", "operation": "delete"]])
    }

    func testOpenCopy_RuleDeleteFails_OpenStillSucceedsAndRemindersGo() async throws {
        deps.rules.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllReminders", "deleteAllDrafts", "deleteAllFavorites", "saveTags []"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }

    func testOpenCopy_ReminderDeleteFails_OpenStillSucceeds() async throws {
        deps.reminders.deleteError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllDrafts", "deleteAllFavorites", "saveTags []"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }

    func testOpenCopy_FavoriteAndTagDeletesFail_OpenStillSucceeds() async throws {
        deps.favorites.deleteError = NSError(domain: "store", code: 1)
        deps.tags.saveError = NSError(domain: "store", code: 1)
        let sut = OpenSpaceCopyUseCaseImpl(deps: deps)

        try await sut.execute(url: URL(fileURLWithPath: "/tmp/copy.keep"))

        XCTAssertEqual(log, ["snapshot", "openCopy", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertEqual(deps.recorder.metadata, [
            ["layer": "local_store", "entity_type": "favorite", "operation": "delete"],
            ["layer": "local_store", "entity_type": "tag", "operation": "delete"]
        ])
    }
}
