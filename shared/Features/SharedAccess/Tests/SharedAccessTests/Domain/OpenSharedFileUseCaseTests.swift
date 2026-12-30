import Foundation
import SharedAccess
import XCTest

/// Opening another file snapshots the data it replaces first, then deletes what belongs to the previous one.
@MainActor
final class OpenSharedFileUseCaseTests: XCTestCase {
    private let url = URL(fileURLWithPath: "/tmp/other.keep")
    private var log: [String] = []
    private var deps: ReplaceDataTestDeps!

    override func setUp() async throws {
        try await super.setUp()
        log = []
        deps = ReplaceDataTestDeps { [unowned self] in self.log.append($0) }
    }

    func testOpenSharedFile_SnapshotsBeforeOpening() async throws {
        try await OpenSharedFileUseCaseImpl(deps: deps).execute(url: url)

        // Drafts belong to the previous file (ADR 0037), and so do private rules and reminders.
        // Rules go first, so a generator run between the deletes can't draft them again.
        XCTAssertEqual(log, ["snapshot", "open", "deleteAllPrivateRules", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertTrue(deps.recorder.metadata.isEmpty)
    }

    func testOpenSharedFile_FailedOpen_KeepsDrafts() async {
        deps.sharing.openError = NSError(domain: "icloud", code: 1)

        do {
            try await OpenSharedFileUseCaseImpl(deps: deps).execute(url: url)
            XCTFail("expected the open to fail")
        } catch {}

        XCTAssertEqual(log, ["snapshot"])
    }

    func testOpenSharedFile_FailedSnapshot_StopsTheOpen() async {
        deps.recovery.snapshotError = NSError(domain: "disk", code: 1)

        do {
            try await OpenSharedFileUseCaseImpl(deps: deps).execute(url: url)
            XCTFail("expected the snapshot to fail")
        } catch {}

        XCTAssertEqual(log, [])
    }

    func testOpenSharedFile_DraftDeleteFails_OpenStillSucceeds() async throws {
        deps.drafts.deleteError = NSError(domain: "store", code: 1)

        try await OpenSharedFileUseCaseImpl(deps: deps).execute(url: url)

        XCTAssertEqual(log, ["snapshot", "open", "deleteAllPrivateRules", "deleteAllReminders"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "transaction", "operation": "delete"]])
    }

    func testOpenSharedFile_RuleDeleteFails_OpenStillSucceedsAndRemindersGo() async throws {
        deps.rules.deleteError = NSError(domain: "store", code: 1)

        try await OpenSharedFileUseCaseImpl(deps: deps).execute(url: url)

        XCTAssertEqual(log, ["snapshot", "open", "deleteAllReminders", "deleteAllDrafts"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }

    func testOpenSharedFile_ReminderDeleteFails_OpenStillSucceeds_AndTracksIt() async throws {
        deps.reminders.deleteError = NSError(domain: "store", code: 1)

        try await OpenSharedFileUseCaseImpl(deps: deps).execute(url: url)

        XCTAssertEqual(log, ["snapshot", "open", "deleteAllPrivateRules", "deleteAllDrafts"])
        XCTAssertEqual(deps.recorder.metadata, [["layer": "local_store", "entity_type": "recurring_rule", "operation": "delete"]])
    }
}
