import Assets
import CoreDomain
@testable import Tags
import TestSupport
import XCTest

@MainActor
final class TagsPickerViewModelTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        observe = StubObserveTagsUseCase()
        create = SpyCreateTagUseCase()
        analytics = MockAnalyticsService()
    }

    override func tearDown() async throws {
        observation?.cancel()
        observation = nil
        try await super.tearDown()
    }

    // MARK: - Sections

    func testSectionsAreSelectedRecentAndTheRest() async {
        let sut = await makeStartedSUT(
            tags: ["family", "gifts", "groceries", "kids", "vacation", "work"],
            selected: ["work", "groceries"],
            recent: ["vacation", "work", "deleted", "family"]
        )

        XCTAssertEqual(sut.selectedSection, ["groceries", "work"])
        XCTAssertEqual(sut.recentSection, ["vacation", "family"], "existing, unselected, most recent first")
        XCTAssertEqual(sut.allSection, ["gifts", "kids"])
        XCTAssertEqual(sut.selection, ["groceries", "work"])
    }

    func testRecentIsLimitedToFive() async {
        let tags = ["a", "b", "c", "d", "e", "f", "g"]
        let sut = await makeStartedSUT(tags: tags, selected: [], recent: tags)

        XCTAssertEqual(sut.recentSection, ["a", "b", "c", "d", "e"])
        XCTAssertEqual(sut.allSection, ["f", "g"])
    }

    func testTogglingOnlyMovesTheCheckmark() async {
        let sut = await makeStartedSUT(tags: ["family", "gifts", "work"], selected: ["work"], recent: ["family"])

        sut.toggle("work")
        sut.toggle("gifts")

        XCTAssertEqual(sut.selection, ["gifts"])
        XCTAssertEqual(sut.selectedSection, ["work"], "sections stay as they were when the picker opened")
        XCTAssertEqual(sut.recentSection, ["family"])
        XCTAssertEqual(sut.allSection, ["gifts"])
        XCTAssertFalse(sut.isSelected("work"))
        XCTAssertTrue(sut.isSelected("gifts"))
    }

    func testRecentStaysAsFirstLoadedWhenTheListChanges() async {
        let sut = await makeStartedSUT(tags: ["family", "kids"], selected: [], recent: ["family"])

        observe.updates.send([.init(name: "family", count: 1), .init(name: "kids", count: 1), .init(name: "new", count: 0)])
        await waitUntil { sut.allSection == ["kids", "new"] }

        XCTAssertEqual(sut.recentSection, ["family"])
    }

    func testObservingAgainKeepsRecentAndPicksUpTheCurrentTags() async {
        let sut = await makeStartedSUT(tags: ["family", "kids"], selected: [], recent: ["family"])
        observation?.cancel()
        await observation?.value
        XCTAssertEqual(observe.updates.activeStreamCount, 0)
        observe.updates.send([.init(name: "family", count: 1), .init(name: "new", count: 0)])
        XCTAssertEqual(sut.allSection, ["kids"], "nothing arrives after the cancellation")

        startObserving(sut)

        await waitUntil { sut.allSection == ["new"] }
        XCTAssertEqual(sut.recentSection, ["family"])
    }

    func testEmptyWhenNoTagsAndNothingSelected() async {
        let sut = await makeStartedSUT(tags: [], selected: [], recent: [])

        XCTAssertTrue(sut.isEmpty)
    }

    // MARK: - Search

    func testSearchIsOneFlatListWithTheNormalizedAddRow() async {
        let sut = await makeStartedSUT(tags: ["gifts", "work"], selected: ["work"], recent: [])

        sut.searchText = " Gift "

        XCTAssertTrue(sut.isSearching)
        XCTAssertEqual(sut.searchResults, ["gifts"])
        XCTAssertEqual(sut.addRowName, "gift")
        sut.searchText = "WORK"
        XCTAssertEqual(sut.searchResults, ["work"])
        XCTAssertNil(sut.addRowName, "an exact match, selected or not, gets no add row")
    }

    func testAddRowCreatesSelectsAndClearsTheSearch() async {
        let sut = await makeStartedSUT(tags: ["work"], selected: ["work"], recent: [])
        sut.searchText = "Road Trip"

        await sut.addFromSearch()

        XCTAssertEqual(create.created, ["road trip"])
        XCTAssertEqual(sut.selection, ["road trip", "work"])
        XCTAssertEqual(sut.selectedSection, ["work", "road trip"], "a created tag joins Selected")
        XCTAssertEqual(sut.searchText, "")
    }

    func testFailedAddSelectsNothingAndShowsAnError() async {
        let sut = await makeStartedSUT(tags: [], selected: [], recent: [])
        create.error = StubError()
        sut.searchText = "trip"

        await sut.addFromSearch()

        XCTAssertEqual(sut.selection, [])
        XCTAssertEqual(sut.searchText, "trip")
        XCTAssertEqual(sut.errorMessage, Strings.Tags.addError)
        XCTAssertEqual(analytics.errorMetadata.first?["entity_type"], "tag")
        XCTAssertEqual(analytics.errorMetadata.first?["operation"], "create")
    }

    func testReturnSelectsAnExactMatchWithoutCreating() async {
        let sut = await makeStartedSUT(tags: ["gifts"], selected: [], recent: [])
        sut.searchText = "Gifts"

        await sut.submitSearch()

        XCTAssertEqual(create.created, [])
        XCTAssertEqual(sut.selection, ["gifts"])
        XCTAssertEqual(sut.searchText, "")
    }

    func testReturnWithoutAMatchAddsTheTag() async {
        let sut = await makeStartedSUT(tags: [], selected: [], recent: [])
        sut.searchText = "trip"

        await sut.submitSearch()

        XCTAssertEqual(create.created, ["trip"])
        XCTAssertEqual(sut.selection, ["trip"])
    }

    // MARK: - Private Variables

    private var observe: StubObserveTagsUseCase!
    private var create: SpyCreateTagUseCase!
    private var analytics: MockAnalyticsService!
    private var observation: Task<Void, Never>?
}

// MARK: - Private Methods

private extension TagsPickerViewModelTests {
    /// Reads the tag list as the view's `.task` does.
    func startObserving(_ sut: TagsPickerViewModel) {
        observation = Task { await sut.observeTags() }
    }

    func makeStartedSUT(
        tags: [String],
        selected: [String],
        recent: [String]
    ) async -> TagsPickerViewModel {
        observe.updates.send(tags.map { TagUsage(name: $0, count: 1) })
        let sut = TagsPickerViewModel(
            deps: TestTagsViewModelDeps(
                observe: observe,
                create: create,
                rename: SpyRenameTagUseCase(),
                delete: SpyDeleteTagUseCase(),
                recent: StubGetRecentTagsUseCase(tags: recent),
                analytics: analytics
            ),
            selectedTags: selected
        )
        startObserving(sut)
        await waitUntil { sut.hasLoaded }
        return sut
    }
}
