import Combine
import CoreDomain
@testable import Tags
import XCTest

final class TagUseCasesTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        repository = MockTagRepository()
        storage = MockUserDefaultsStorage()
    }

    // MARK: - Get / Observe

    func testGetReturnsUsageWithCounts() async throws {
        repository.usage = [TagUsage(name: "food", count: 3), TagUsage(name: "kids", count: 0)]

        let tags = try await GetTagsUseCaseImpl(tagRepository: repository).execute()

        XCTAssertEqual(tags, [TagUsage(name: "food", count: 3), TagUsage(name: "kids", count: 0)])
    }

    func testObservePassesRepositoryUpdatesThrough() {
        var received: [[TagUsage]] = []
        let cancellable = ObserveTagsUseCaseImpl(tagRepository: repository).execute().sink { received.append($0) }
        defer { cancellable.cancel() }

        repository.usageSubject.send([TagUsage(name: "beach", count: 1)])

        XCTAssertEqual(received, [[TagUsage(name: "beach", count: 1)]])
    }

    // MARK: - Rename

    func testRenameNormalizesAndRenamesInRecents() async throws {
        storage.recentTags = ["food", "trip", "kids"]

        try await makeRename().execute(tag: "trip", to: "  Travel ")

        XCTAssertEqual(repository.renamed.map(\.newName), ["travel"])
        XCTAssertEqual(storage.recentTags, ["food", "travel", "kids"])
    }

    func testRenameOntoARecentTagKeepsTheEarlierPosition() async throws {
        storage.recentTags = ["trip", "food", "travel"]

        try await makeRename().execute(tag: "travel", to: "trip")

        XCTAssertEqual(storage.recentTags, ["trip", "food"])
    }

    func testRenameToAnEmptyNameThrowsWithoutWriting() async {
        storage.recentTags = ["trip"]

        do {
            try await makeRename().execute(tag: "trip", to: " \n")
            XCTFail("expected TagNameError.empty")
        } catch {
            XCTAssertEqual(error as? TagNameError, .empty)
        }

        XCTAssertTrue(repository.renamed.isEmpty)
        XCTAssertEqual(storage.recentTags, ["trip"])
    }

    func testRenameOntoAnExistingTagThrowsWithoutWriting() async {
        repository.usage = [TagUsage(name: "trip", count: 2), TagUsage(name: "travel", count: 5)]
        storage.recentTags = ["trip", "travel"]

        do {
            try await makeRename().execute(tag: "trip", to: "Travel")
            XCTFail("expected TagNameError.alreadyExists")
        } catch {
            XCTAssertEqual(error as? TagNameError, .alreadyExists)
        }

        XCTAssertTrue(repository.renamed.isEmpty)
        XCTAssertEqual(storage.recentTags, ["trip", "travel"])
    }

    func testRenameToTheSameNameDoesNothing() async throws {
        repository.usage = [TagUsage(name: "trip", count: 2)]

        try await makeRename().execute(tag: "trip", to: " TRIP ")

        XCTAssertTrue(repository.renamed.isEmpty)
    }

    func testFailedRenamePropagatesAndKeepsRecents() async {
        storage.recentTags = ["trip"]
        repository.error = StubError()

        do {
            try await makeRename().execute(tag: "trip", to: "travel")
            XCTFail("expected the repository error")
        } catch {
            XCTAssertTrue(error is StubError)
        }

        XCTAssertEqual(storage.recentTags, ["trip"])
    }

    // MARK: - Delete

    func testDeleteRemovesEverywhereAndFromRecents() async throws {
        storage.recentTags = ["food", "trip"]

        try await makeDelete().execute(tag: "trip")

        XCTAssertEqual(repository.removed, ["trip"])
        XCTAssertEqual(storage.recentTags, ["food"])
    }

    func testFailedDeletePropagatesAndKeepsRecents() async {
        storage.recentTags = ["trip"]
        repository.error = StubError()

        do {
            try await makeDelete().execute(tag: "trip")
            XCTFail("expected the repository error")
        } catch {
            XCTAssertTrue(error is StubError)
        }

        XCTAssertEqual(storage.recentTags, ["trip"])
    }

    // MARK: - Private Variables

    private var repository: MockTagRepository!
    private var storage: MockUserDefaultsStorage!
}

// MARK: - Private Methods

private extension TagUseCasesTests {
    func makeRename() -> RenameTagUseCaseImpl {
        RenameTagUseCaseImpl(deps: TestTagsDeps(tagRepository: repository, userDefaultsStorage: storage))
    }

    func makeDelete() -> DeleteTagUseCaseImpl {
        DeleteTagUseCaseImpl(deps: TestTagsDeps(tagRepository: repository, userDefaultsStorage: storage))
    }
}
