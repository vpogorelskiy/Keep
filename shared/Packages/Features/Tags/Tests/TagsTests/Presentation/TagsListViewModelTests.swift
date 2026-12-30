import Assets
import CoreDomain
@testable import Tags
import TestSupport
import XCTest

@MainActor
final class TagsListViewModelTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        observe = StubObserveTagsUseCase()
        create = SpyCreateTagUseCase()
        rename = SpyRenameTagUseCase()
        delete = SpyDeleteTagUseCase()
        analytics = MockAnalyticsService()
    }

    override func tearDown() async throws {
        observation?.cancel()
        observation = nil
        try await super.tearDown()
    }

    // MARK: - List and search

    func testListFollowsTheTagsLive() async {
        let sut = await makeStartedSUT(tags: [.init(name: "food", count: 3), .init(name: "kids", count: 0)])

        observe.updates.send([.init(name: "food", count: 4)])
        await waitUntil { sut.tags == [.init(name: "food", count: 4)] }

        XCTAssertFalse(sut.isEmpty)
    }

    func testCancellingTheObservationStopsFollowingTheTags() async {
        let work = TagUsage(name: "work", count: 1)
        let sut = await makeStartedSUT(tags: [work])
        XCTAssertEqual(observe.updates.activeStreamCount, 1)

        observation?.cancel()
        await observation?.value
        observe.updates.send([])

        XCTAssertEqual(observe.updates.activeStreamCount, 0)
        XCTAssertEqual(sut.tags, [work])
    }

    func testObservingAgainPicksUpTheCurrentTags() async {
        let sut = await makeStartedSUT(tags: [])
        observation?.cancel()
        await observation?.value
        let beach = TagUsage(name: "beach", count: 1)
        observe.updates.send([beach])

        startObserving(sut)

        await waitUntil { sut.tags == [beach] }
    }

    func testNoTagsIsEmptyOnceLoaded() async {
        let sut = makeSUT()
        XCTAssertFalse(sut.isEmpty, "not empty before the list arrives")

        startObserving(sut)
        await waitUntil { sut.hasLoaded }

        XCTAssertTrue(sut.isEmpty)
    }

    func testSearchFiltersAndOffersTheNormalizedNameWithoutAnExactMatch() async {
        let sut = await makeStartedSUT(tags: [.init(name: "gifts", count: 0), .init(name: "work", count: 7)])

        sut.searchText = " Gift "

        XCTAssertEqual(sut.rows.map(\.name), ["gifts"])
        XCTAssertEqual(sut.addRowName, "gift")
        sut.searchText = "GIFTS"
        XCTAssertNil(sut.addRowName)
        sut.searchText = "trip"
        XCTAssertEqual(sut.rows, [])
        XCTAssertEqual(sut.addRowName, "trip")
    }

    func testAddFromSearchCreatesAndClearsTheSearch() async {
        let sut = await makeStartedSUT(tags: [])
        sut.searchText = "Road Trip"

        await sut.addFromSearch()

        XCTAssertEqual(create.created, ["road trip"])
        XCTAssertEqual(sut.searchText, "")
    }

    func testFailedAddFromSearchKeepsTheSearchAndShowsAnError() async {
        let sut = await makeStartedSUT(tags: [])
        create.error = StubError()
        sut.searchText = "trip"

        await sut.addFromSearch()

        XCTAssertEqual(sut.searchText, "trip")
        XCTAssertEqual(sut.errorMessage, Strings.Tags.addError)
        XCTAssertEqual(analytics.errorMetadata.first?["operation"], "create")
    }

    // MARK: - New Tag

    func testNewTagIsCreatedNormalized() async throws {
        let sut = await makeStartedSUT(tags: [])
        sut.startCreating()
        let editor = try XCTUnwrap(sut.editor)
        sut.editorText = "  Kids "

        await sut.submitName(for: editor)

        XCTAssertEqual(create.created, ["kids"])
    }

    func testNewTagWithAnExistingNameAsksForAnotherWithoutWriting() async throws {
        let sut = await makeStartedSUT(tags: [.init(name: "family", count: 8)])
        sut.startCreating()
        let editor = try XCTUnwrap(sut.editor)
        sut.editorText = "Family"

        await sut.submitName(for: editor)

        XCTAssertEqual(create.created, [])
        let again = try XCTUnwrap(sut.editor)
        XCTAssertEqual(again.purpose, .create)
        XCTAssertNotEqual(again.id, editor.id, "a new alert")
        XCTAssertEqual(sut.message(for: again), Strings.Tags.nameExists("family"))
        XCTAssertEqual(sut.editorText, "Family", "the typed name stays")
        XCTAssertTrue(analytics.errorMetadata.isEmpty)
    }

    func testFailedNewTagShowsAnErrorAndIsTracked() async throws {
        let sut = await makeStartedSUT(tags: [])
        create.error = StubError()
        sut.startCreating()
        let editor = try XCTUnwrap(sut.editor)
        sut.editor = nil // the alert closed
        sut.editorText = "kids"

        await sut.submitName(for: editor)

        XCTAssertEqual(create.created, [])
        XCTAssertNil(sut.editor, "a failed create doesn't bring the alert back")
        XCTAssertEqual(sut.errorMessage, Strings.Tags.addError)
        XCTAssertEqual(analytics.errorMetadata.first?["entity_type"], "tag")
        XCTAssertEqual(analytics.errorMetadata.first?["operation"], "create")
    }

    func testEmptyNameCantBeSubmitted() async throws {
        let sut = await makeStartedSUT(tags: [])
        sut.startCreating()
        sut.editorText = " \n"

        XCTAssertFalse(sut.canSubmitName)
        await sut.submitName(for: try XCTUnwrap(sut.editor))
        XCTAssertEqual(create.created, [])
    }

    // MARK: - Rename

    func testRenameStartsWithTheNameAndTheCount() async throws {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries, .init(name: "gifts", count: 0)])

        sut.startRenaming(groceries)

        XCTAssertEqual(sut.editorText, "groceries")
        XCTAssertEqual(sut.message(for: try XCTUnwrap(sut.editor)), Strings.Tags.usedBy(24))
        sut.startRenaming(.init(name: "gifts", count: 0))
        XCTAssertNil(sut.message(for: try XCTUnwrap(sut.editor)))
    }

    func testRenameNormalizesTheName() async throws {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])
        sut.startRenaming(groceries)
        sut.editorText = " Food "

        await sut.submitName(for: try XCTUnwrap(sut.editor))

        XCTAssertEqual(rename.renamed.map(\.tag), ["groceries"])
        XCTAssertEqual(rename.renamed.map(\.newName), ["food"])
    }

    func testRenameToTheSameNameWritesNothing() async throws {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])
        sut.startRenaming(groceries)
        sut.editorText = "Groceries"

        await sut.submitName(for: try XCTUnwrap(sut.editor))

        XCTAssertTrue(rename.renamed.isEmpty)
    }

    func testRenameOntoAnExistingTagAsksForAnotherName() async throws {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries, .init(name: "family", count: 8)])
        sut.startRenaming(groceries)
        let editor = try XCTUnwrap(sut.editor)
        sut.editorText = "family"

        await sut.submitName(for: editor)

        XCTAssertTrue(rename.renamed.isEmpty)
        let again = try XCTUnwrap(sut.editor)
        XCTAssertEqual(again.purpose, .rename(groceries))
        XCTAssertEqual(sut.message(for: again), Strings.Tags.nameExists("family"))
    }

    func testRenameRefusedByTheUseCaseAsksForAnotherName() async throws {
        // A tag with that name arrived by sync after the list was checked.
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])
        rename.error = TagNameError.alreadyExists
        sut.startRenaming(groceries)
        sut.editorText = "family"

        await sut.submitName(for: try XCTUnwrap(sut.editor))

        XCTAssertEqual(sut.message(for: try XCTUnwrap(sut.editor)), Strings.Tags.nameExists("family"))
        XCTAssertNil(sut.errorMessage)
        XCTAssertTrue(analytics.errorMetadata.isEmpty)
    }

    func testFailedRenameShowsAnErrorAndIsTracked() async throws {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])
        rename.error = StubError()
        sut.startRenaming(groceries)
        let editor = try XCTUnwrap(sut.editor)
        sut.editor = nil // the alert closed
        sut.editorText = "food"

        await sut.submitName(for: editor)

        XCTAssertEqual(sut.errorMessage, Strings.Tags.renameError("groceries"))
        XCTAssertNil(sut.editor)
        XCTAssertEqual(analytics.errorMetadata.first?["entity_type"], "tag")
        XCTAssertEqual(analytics.errorMetadata.first?["operation"], "write")
    }

    // MARK: - Delete

    func testDeletingAUsedTagAsksFirst() async {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])

        await sut.requestDelete(groceries)

        XCTAssertEqual(sut.pendingDeletion?.tag, groceries)
        XCTAssertTrue(delete.deleted.isEmpty)
    }

    func testConfirmedDeletionRunsOnceTheSheetHasClosed() async {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])
        await sut.requestDelete(groceries)

        sut.confirmDeletion()
        XCTAssertNil(sut.pendingDeletion)
        XCTAssertTrue(delete.deleted.isEmpty)
        await sut.runConfirmedDeletion()

        XCTAssertEqual(delete.deleted, ["groceries"])
        XCTAssertNil(sut.toast, "a used tag has no Undo")
    }

    func testClosingTheSheetDeletesNothing() async {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])
        await sut.requestDelete(groceries)

        sut.pendingDeletion = nil
        await sut.runConfirmedDeletion()

        XCTAssertTrue(delete.deleted.isEmpty)
    }

    func testUnusedTagIsDeletedAtOnceWithUndo() async throws {
        let gifts = TagUsage(name: "gifts", count: 0)
        let sut = await makeStartedSUT(tags: [gifts])

        await sut.requestDelete(gifts)

        XCTAssertEqual(delete.deleted, ["gifts"])
        XCTAssertNil(sut.pendingDeletion)
        let toast = try XCTUnwrap(sut.toast)
        XCTAssertEqual(toast.message, Strings.Tags.deleted("gifts"))
        XCTAssertEqual(toast.actionTitle, Strings.Tags.undo)

        toast.action?()
        await waitUntil { self.create.created == ["gifts"] }
    }

    func testFailedUndoOffersUndoAgain() async throws {
        let gifts = TagUsage(name: "gifts", count: 0)
        let sut = await makeStartedSUT(tags: [gifts])
        await sut.requestDelete(gifts)
        create.error = StubError()

        try XCTUnwrap(sut.toast).action?()

        await waitUntil { sut.toast?.message == Strings.Tags.restoreError("gifts") }
        XCTAssertEqual(sut.toast?.actionTitle, Strings.Tags.undo)
        XCTAssertEqual(analytics.errorMetadata.first?["operation"], "create")
    }

    func testFailedConfirmedDeletionShowsAnErrorAndIsTracked() async {
        let groceries = TagUsage(name: "groceries", count: 24)
        let sut = await makeStartedSUT(tags: [groceries])
        await sut.requestDelete(groceries)
        sut.confirmDeletion()
        delete.error = StubError()

        await sut.runConfirmedDeletion()

        XCTAssertNil(sut.pendingDeletion)
        XCTAssertNil(sut.toast, "a used tag has no Undo, also when its delete fails")
        XCTAssertEqual(sut.errorMessage, Strings.Tags.deleteError("groceries"))
        XCTAssertEqual(analytics.errorMetadata.first?["operation"], "delete")
    }

    func testFailedDeleteShowsAnErrorAndIsTracked() async {
        let gifts = TagUsage(name: "gifts", count: 0)
        let sut = await makeStartedSUT(tags: [gifts])
        delete.error = StubError()

        await sut.requestDelete(gifts)

        XCTAssertNil(sut.toast)
        XCTAssertEqual(sut.errorMessage, Strings.Tags.deleteError("gifts"))
        XCTAssertEqual(analytics.errorMetadata.first?["operation"], "delete")
    }

    // MARK: - Private Variables

    private var observe: StubObserveTagsUseCase!
    private var create: SpyCreateTagUseCase!
    private var rename: SpyRenameTagUseCase!
    private var delete: SpyDeleteTagUseCase!
    private var analytics: MockAnalyticsService!
    private var observation: Task<Void, Never>?
}

// MARK: - Private Methods

private extension TagsListViewModelTests {
    /// Reads the tag list as the view's `.task` does.
    func startObserving(_ sut: TagsListViewModel) {
        observation = Task { await sut.observeTags() }
    }

    func makeSUT() -> TagsListViewModel {
        TagsListViewModel(
            deps: TestTagsViewModelDeps(
                observe: observe,
                create: create,
                rename: rename,
                delete: delete,
                recent: StubGetRecentTagsUseCase(tags: []),
                analytics: analytics
            ),
            alertTransition: .zero
        )
    }

    func makeStartedSUT(tags: [TagUsage]) async -> TagsListViewModel {
        observe.updates.send(tags)
        let sut = makeSUT()
        startObserving(sut)
        await waitUntil { sut.hasLoaded && sut.tags == tags }
        return sut
    }
}
