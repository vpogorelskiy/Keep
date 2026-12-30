import AutomergeStoreApi
@testable import DocumentFileStorage
import Foundation
import StorageApi
import TestSupport
import XCTest

final class DocumentSpaceFileTests: XCTestCase {
    private let url = URL(string: "content://documents/space.keep")!
    private var directory: URL!
    private var access: FakeDocumentAccess!
    private var delegate: FakeSpaceFileDelegate!
    private var workingCopies: WorkingCopyStore!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        access = FakeDocumentAccess()
        try access.persistAccess(to: url)
        delegate = FakeSpaceFileDelegate()
        workingCopies = WorkingCopyStore(directory: directory)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Open

    func test_open_handsOverTheBytesAndWritesNothing() async throws {
        let file = try await openFile("a.")

        XCTAssertEqual(delegate.opened, data("a."))
        XCTAssertEqual(access.writeCount, 0)
        XCTAssertFalse(file.hasUnwrittenChanges)
        XCTAssertTrue(try file.conflictCopies().isEmpty)
    }

    func test_open_whenTheDocumentChangesDuringTheRead_readsItAgain() async throws {
        access.put(data("old."), at: url)
        access.onRead = { [access, url] in
            access?.onRead = nil
            access?.put(Data("new.".utf8), at: url)
        }

        let file = makeFile()
        _ = try await file.open()

        XCTAssertEqual(delegate.opened, data("new."))
    }

    func test_open_whenTheKeptCopyDiffers_offersItForMergingWithSharedHistoryOnly() async throws {
        try workingCopies.save(data("a.unsent."), for: url)

        let file = try await openFile("a.other.")

        let copies = try file.conflictCopies()
        XCTAssertEqual(copies.map(\.contents), [data("a.unsent.")])
        XCTAssertEqual(copies.map(\.requiresSharedHistory), [true])
        try file.discardConflictCopies(copies)
        XCTAssertTrue(try file.conflictCopies().isEmpty)
        XCTAssertEqual(try workingCopies.contents(for: url), data("a.unsent."), "kept until the next write")
    }

    func test_open_ofAnInterruptedWriteOfThisDevice_opensTheKeptCopyAndIsBehind() async throws {
        try workingCopies.save(data("abc."), for: url)

        let file = try await openFile("ab")

        XCTAssertEqual(delegate.opened, data("abc."))
        XCTAssertTrue(file.hasUnwrittenChanges)
        XCTAssertEqual(access.writeCount, 0, "opening never writes")
        let result = try await file.write(expecting: nil)
        XCTAssertTrue(result.isWritten)
        XCTAssertEqual(access.contents(of: url), data("abc."))
    }

    /// A compacting save replaced the copy while the write ran, so the document isn't the start of the copy.
    func test_open_afterAnInterruptedWriteWithANewerCopy_opensTheCopyAndWritesIt() async throws {
        let killed = try await openFile("a.")
        delegate.contents = data("a.bcd.")
        access.onRead = { [access, delegate, data = data("compact.")] in
            access?.onRead = nil
            delegate?.contents = data
            XCTAssertEqual(try? killed.keepChanges(), true)
        }
        access.writeFailure = .unavailable(description: "killed")
        access.bytesOfAFailingWrite = 3
        _ = try? await killed.write(expecting: nil)
        access.writeFailure = nil

        let file = makeFile()
        _ = try await file.open()

        XCTAssertEqual(delegate.opened, data("compact."))
        XCTAssertTrue(file.hasUnwrittenChanges)
        _ = try await file.write(expecting: nil)
        XCTAssertEqual(access.contents(of: url), data("compact."))
        XCTAssertEqual(try keptFiles().count, 1, "only the copy is left")
    }

    func test_open_afterAnInterruptedWriteAndACompactingSave_opensTheCopy() async throws {
        let killed = try await openFile("a.")
        delegate.contents = data("a.bcd.")
        access.writeFailure = .unavailable(description: "offline")
        access.bytesOfAFailingWrite = 3
        _ = try? await killed.write(expecting: nil)
        delegate.contents = data("compact.")
        _ = try killed.keepChanges()

        _ = try await makeFile().open()

        XCTAssertEqual(delegate.opened, data("compact."))
    }

    func test_open_whenTheKeptCopyCantBeRead_saysSoAndDoesntReplaceIt() async throws {
        try breakTheKeptCopy()
        let file = try await openFile("a.")

        XCTAssertThrowsError(try file.conflictCopies()) { error in
            guard case .readFailed = error as? DocumentOpenError else {
                return XCTFail("expected .readFailed, got \(error)")
            }
        }
        delegate.contents = data("a.b.")
        _ = try file.keepChanges()

        XCTAssertEqual(try workingCopies.contents(for: url), data("a.b."))
        XCTAssertEqual(try keptFiles().count, 2, "the unreadable copy was set aside")
        XCTAssertTrue(try file.conflictCopies().isEmpty)
    }

    func test_keepChanges_whenTheOfferedCopyWasntMerged_setsItAside() async throws {
        try workingCopies.save(data("a.unsent."), for: url)
        let file = try await openFile("a.other.")

        _ = try file.keepChanges()

        XCTAssertEqual(try workingCopies.contents(for: url), data("a.other."))
        XCTAssertEqual(
            Set(try keptFiles().map { try Data(contentsOf: $0) }),
            [data("a.other."), data("a.unsent.")]
        )
    }

    func test_open_ofAnotherUnreadableDocument_failsAndLeavesItAlone() async throws {
        try workingCopies.save(data("abc."), for: url)

        do {
            _ = try await openFile("?broken")
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .unreadable(description: "test"))
        }

        XCTAssertEqual(access.contents(of: url), data("?broken"))
        XCTAssertEqual(try workingCopies.contents(for: url), data("abc."))
    }

    // MARK: - Write

    func test_write_whenTheDocumentIsUnchanged_writesItAndKeepsACopy() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")

        let result = try await file.write(expecting: nil)

        XCTAssertTrue(result.isWritten)
        XCTAssertEqual(access.contents(of: url), data("a.b."))
        XCTAssertEqual(try workingCopies.contents(for: url), data("a.b."))
        XCTAssertFalse(file.hasUnwrittenChanges)
    }

    func test_write_whenTheDocumentAlreadyHasTheBytes_doesntWrite() async throws {
        let file = try await openFile("a.")

        let result = try await file.write(expecting: nil)

        XCTAssertTrue(result.isWritten)
        XCTAssertEqual(access.writeCount, 0)
    }

    func test_write_whenTheDocumentChanged_returnsItsBytesUntilTheyAreMerged() async throws {
        let file = try await openFile("a.")
        access.put(data("a.other."), at: url)
        delegate.contents = data("a.mine.")

        let first = try await file.write(expecting: nil)
        let again = try await file.write(expecting: nil)
        guard case let .versionMismatch(contents, version) = first else { return XCTFail("expected a mismatch") }

        XCTAssertFalse(again.isWritten, "the bytes were never merged")
        XCTAssertEqual(contents, data("a.other."))
        XCTAssertEqual(access.contents(of: url), data("a.other."))
        XCTAssertTrue(file.hasUnwrittenChanges)

        delegate.contents = data("a.mine.other.")
        let merged = try await file.write(expecting: version)

        XCTAssertTrue(merged.isWritten)
        XCTAssertEqual(access.contents(of: url), data("a.mine.other."))
        XCTAssertFalse(file.hasUnwrittenChanges)
    }

    func test_write_thatFails_keepsTheChangesForTheNextOpen() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")
        access.writeFailure = .unavailable(description: "offline")

        await assertThrows(DocumentAccessError.unavailable(description: "offline")) {
            _ = try await file.write(expecting: nil)
        }

        XCTAssertTrue(file.hasUnwrittenChanges)
        XCTAssertEqual(try workingCopies.contents(for: url), data("a.b."))
        let reopened = makeFile()
        _ = try await reopened.open()
        XCTAssertEqual(try reopened.conflictCopies().map(\.contents), [data("a.b.")])
    }

    func test_write_afterAnInterruptedOne_replacesTheRest() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("compact.")
        access.writeFailure = .unavailable(description: "offline")
        access.bytesOfAFailingWrite = 4
        await assertThrows(DocumentAccessError.unavailable(description: "offline")) {
            _ = try await file.write(expecting: nil)
        }
        access.writeFailure = nil
        // Not the start of the bytes written now, only of the interrupted write.
        delegate.contents = data("changed.")

        let result = try await file.write(expecting: nil)

        XCTAssertTrue(result.isWritten)
        XCTAssertEqual(access.contents(of: url), data("changed."))
    }

    func test_write_whenTheCopyCantBeKept_failsAndSaysSo() async throws {
        let file = try await openFile("a.")
        // A file where the directory belongs.
        try data("x").write(to: directory)
        delegate.contents = data("a.b.")

        do {
            _ = try await file.write(expecting: nil)
            XCTFail("expected the write to fail")
        } catch {
            XCTAssertFalse(file.hasUnwrittenChanges, "nothing kept the changes")
        }
        XCTAssertEqual(access.contents(of: url), data("a."))
    }

    // MARK: - Keep

    func test_keepChanges_keepsACopyWithoutAskingTheStorage() async throws {
        let file = try await openFile("a.")
        access.failure = .unavailable(description: "offline")
        delegate.contents = data("a.b.")

        XCTAssertTrue(try file.keepChanges())

        XCTAssertEqual(try workingCopies.contents(for: url), data("a.b."))
        XCTAssertTrue(file.hasUnwrittenChanges)
    }

    func test_keepChanges_whenTheCopyCantBeKept_failsAndSaysSo() async throws {
        let file = try await openFile("a.")
        // A file where the directory belongs.
        try data("x").write(to: directory)
        delegate.contents = data("a.b.")

        XCTAssertThrowsError(try file.keepChanges())

        XCTAssertFalse(file.hasUnwrittenChanges, "nothing kept the changes")
    }

    /// The copy kept before still has changes the document never got.
    func test_keepChanges_whenALaterCopyCantBeKept_staysBehind() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")
        _ = try file.keepChanges()
        try FileManager.default.removeItem(at: directory)
        try data("x").write(to: directory)

        XCTAssertThrowsError(try file.keepChanges())

        XCTAssertTrue(file.hasUnwrittenChanges)
    }

    func test_keepChanges_whileAWriteRuns_leavesThemDue() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")
        access.onRead = { [access, delegate, data = data("a.b.c.")] in
            access?.onRead = nil
            delegate?.contents = data
            XCTAssertEqual(try? file.keepChanges(), true)
        }

        let first = try await file.write(expecting: nil)

        XCTAssertTrue(first.isWritten)
        XCTAssertEqual(access.contents(of: url), data("a.b."))
        XCTAssertEqual(try workingCopies.contents(for: url), data("a.b.c."))
        XCTAssertTrue(file.hasUnwrittenChanges)

        _ = try await file.write(expecting: nil)

        XCTAssertEqual(access.contents(of: url), data("a.b.c."))
        XCTAssertFalse(file.hasUnwrittenChanges)
    }

    // MARK: - Recheck

    func test_recheck_afterReadingAhead_usesWhatWasRead() async throws {
        let file = try await openFile("a.")
        access.put(data("a.other."), at: url)
        await file.readAhead()
        let reads = access.readCount

        let result = await file.recheck(knownVersion: nil)

        XCTAssertEqual(result, .unchanged)
        XCTAssertEqual(delegate.received, [data("a.other.")])
        XCTAssertEqual(access.readCount, reads)
    }

    func test_recheck_whenTheDocumentChangedAfterReadingAhead_readsItAgain() async throws {
        let file = try await openFile("a.")
        access.put(data("a.other."), at: url)
        await file.readAhead()
        access.put(data("a.other.later."), at: url)

        _ = await file.recheck(knownVersion: nil)

        XCTAssertEqual(delegate.received, [data("a.other.later.")])
    }

    func test_readAhead_ofAnUnchangedDocument_readsNothing() async throws {
        let file = try await openFile("a.")
        let reads = access.readCount

        await file.readAhead()

        XCTAssertEqual(access.readCount, reads)
    }

    func test_recheck_whileAWriteRuns_doesntWaitForIt() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")
        let isReading = expectation(description: "the write reads the document")
        access.onRead = { [access] in
            access?.onRead = nil
            isReading.fulfill()
        }
        access.readGate = AsyncGate()
        let write = Task { try await file.write(expecting: nil) }
        await fulfillment(of: [isReading], timeout: 5)

        let result = await file.recheck(knownVersion: nil)
        await access.readGate?.open()

        XCTAssertEqual(result, .unchanged)
        let written = try await write.value
        XCTAssertTrue(written.isWritten)
    }

    func test_recheck_ofAnUnchangedDocument_readsNothing() async throws {
        let file = try await openFile("a.")
        let reads = access.readCount

        let result = await file.recheck(knownVersion: nil)

        XCTAssertEqual(result, .unchanged)
        XCTAssertEqual(access.readCount, reads)
    }

    /// Another app wrote the file past its provider, which still reports the old size and date.
    func test_recheck_whenTheMetadataMissesAChange_readsTheDocumentAfterFiveMinutes() async throws {
        let written = Date(timeIntervalSince1970: 50_000)
        let clock = TestClock(now: written.addingTimeInterval(60))
        access.put(data("a."), at: url, modificationDate: written)
        let file = makeFile(clock: clock)
        _ = try await file.open()
        access.put(data("b."), at: url, modificationDate: written)

        _ = await file.recheck(knownVersion: nil)
        XCTAssertTrue(delegate.received.isEmpty)
        clock.now += 5 * 60
        _ = await file.recheck(knownVersion: nil)

        XCTAssertEqual(delegate.received, [data("b.")])
    }

    func test_recheck_ofADocumentWrittenJustNow_readsItAgain() async throws {
        let now = Date(timeIntervalSince1970: 50_000)
        access.put(data("a."), at: url, modificationDate: now)
        let file = makeFile(clock: TestClock(now: now))
        _ = try await file.open()
        // Within the resolution of the provider's modification dates.
        access.put(data("b."), at: url, modificationDate: now)

        _ = await file.recheck(knownVersion: nil)

        XCTAssertEqual(delegate.received, [data("b.")])
    }

    func test_recheck_ofAChangedDocument_handsItOverAndLetsTheNextWriteReplaceIt() async throws {
        let file = try await openFile("a.")
        access.put(data("a.other."), at: url)

        let result = await file.recheck(knownVersion: nil)
        delegate.contents = data("merged.")
        let write = try await file.write(expecting: nil)

        XCTAssertEqual(result, .unchanged)
        XCTAssertEqual(delegate.received, [data("a.other.")])
        XCTAssertTrue(write.isWritten)
        XCTAssertEqual(access.contents(of: url), data("merged."))
    }

    func test_recheck_whenAWriteFoundAChangeThatWasntMerged_handsItOver() async throws {
        let file = try await openFile("a.")
        access.put(data("a.other."), at: url)
        delegate.contents = data("a.mine.")
        _ = try await file.write(expecting: nil)

        _ = await file.recheck(knownVersion: nil)

        XCTAssertEqual(delegate.received, [data("a.other.")])
    }

    func test_recheck_whileBehind_asksForAWrite() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")
        access.writeFailure = .unavailable(description: "offline")
        _ = try? await file.write(expecting: nil)

        _ = await file.recheck(knownVersion: nil)

        XCTAssertEqual(delegate.needsWriteCount, 1)
    }

    func test_recheck_ofAnInterruptedWrite_asksForAWriteInsteadOfLosingTheFile() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.bcd.")
        access.writeFailure = .unavailable(description: "offline")
        access.bytesOfAFailingWrite = 3
        _ = try? await file.write(expecting: nil)

        let result = await file.recheck(knownVersion: nil)

        XCTAssertEqual(result, .unchanged)
        XCTAssertEqual(delegate.needsWriteCount, 1)
        XCTAssertTrue(delegate.received.isEmpty)
    }

    func test_recheck_whenAnotherAppIsStillWriting_readsAgainBeforeGivingUp() async throws {
        let file = try await openFile("a.")
        access.put(data("?half"), at: url)
        delegate.onUnreadable = { [access, url] in
            access?.put(Data("a.other.".utf8), at: url)
        }

        let result = await file.recheck(knownVersion: nil)

        XCTAssertEqual(result, .unchanged)
        XCTAssertEqual(delegate.received, [data("a.other.")])
    }

    func test_recheck_ofADocumentThatStaysUnreadable_isLost() async throws {
        let file = try await openFile("a.")
        access.put(data("?broken"), at: url)

        let result = await file.recheck(knownVersion: nil)

        XCTAssertEqual(result, .lost(.unreadable(description: "test")))
        XCTAssertEqual(access.contents(of: url), data("?broken"))
    }

    func test_recheck_reportsWhatHappenedToTheDocument() async throws {
        let file = try await openFile("a.")

        access.failure = .unavailable(description: "offline")
        let offline = await file.recheck(knownVersion: nil)
        access.failure = nil
        access.delete(url)
        let deleted = await file.recheck(knownVersion: nil)
        access.revokeAccess(to: url)
        let revoked = await file.recheck(knownVersion: nil)

        XCTAssertEqual(offline, .unchanged)
        XCTAssertEqual(deleted, .lost(.missing))
        XCTAssertEqual(revoked, .lost(.accessDenied))
    }

    // MARK: - Close

    func test_close_writesWhatIsStillDue() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")
        file.setNeedsWrite()

        await file.close()

        XCTAssertEqual(access.contents(of: url), data("a.b."))
        XCTAssertFalse(file.isOpen)
    }

    func test_close_whenTheDocumentChanged_keepsTheChangesHere() async throws {
        let file = try await openFile("a.")
        access.put(data("a.other."), at: url)
        delegate.contents = data("a.mine.")
        file.setNeedsWrite()

        await file.close()

        XCTAssertEqual(access.contents(of: url), data("a.other."))
        XCTAssertEqual(try workingCopies.contents(for: url), data("a.mine."))
    }

    func test_closeDiscardingChanges_writesNothing() async throws {
        let file = try await openFile("a.")
        delegate.contents = data("a.b.")
        file.setNeedsWrite()

        await file.closeDiscardingChanges()

        XCTAssertEqual(access.contents(of: url), data("a."))
    }
}

// MARK: - Helpers

private extension DocumentSpaceFileTests {
    func data(_ text: String) -> Data {
        Data(text.utf8)
    }

    func keptFiles() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
    }

    /// Puts a folder where the copy belongs, which can't be read as a file.
    func breakTheKeptCopy() throws {
        try workingCopies.save(data("a.unsent."), for: url)
        let copy = try XCTUnwrap(keptFiles().first)
        try FileManager.default.removeItem(at: copy)
        try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
    }

    func makeFile(clock: TestClock = TestClock(now: Date())) -> DocumentSpaceFile {
        let file = DocumentSpaceFile(
            url: url,
            access: access,
            workingCopies: workingCopies,
            timing: DocumentSpaceFile.Timing(now: { clock.now }, unreadableRetryDelay: .milliseconds(50))
        )
        file.delegate = delegate
        return file
    }

    func openFile(_ contents: String) async throws -> DocumentSpaceFile {
        access.put(data(contents), at: url)
        let file = makeFile()
        _ = try await file.open()
        return file
    }

    func assertThrows<E: Error & Equatable>(
        _ expected: E,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ action: () async throws -> Void
    ) async {
        do {
            try await action()
            XCTFail("expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? E, expected, file: file, line: line)
        }
    }
}

private extension SpaceFileWriteResult {
    var isWritten: Bool {
        if case .written = self { return true }
        return false
    }
}

/// A clock the test moves on; read and moved from one test at a time.
private final class TestClock: @unchecked Sendable {
    var now: Date

    init(now: Date) {
        self.now = now
    }
}
