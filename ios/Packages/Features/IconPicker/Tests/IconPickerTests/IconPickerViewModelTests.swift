import IconPickerApi
import Icons
import XCTest
@testable import IconPicker

@MainActor
final class IconPickerViewModelTests: XCTestCase {
    // MARK: - Selection

    func testOpensWithTheCurrentIconSelectedAndConfirmDisabled() {
        let viewModel = makeViewModel(currentIconId: Constants.salad)

        XCTAssertEqual(viewModel.selectedIconId, Constants.salad)
        XCTAssertFalse(viewModel.isConfirmEnabled)
    }

    func testTapSelectsAndEnablesConfirmOnlyForAnotherIcon() {
        let viewModel = makeViewModel(currentIconId: Constants.salad)

        viewModel.select(Constants.car)
        XCTAssertEqual(viewModel.selectedIconId, Constants.car)
        XCTAssertTrue(viewModel.isConfirmEnabled)

        viewModel.select(Constants.salad)
        XCTAssertFalse(viewModel.isConfirmEnabled)
    }

    func testPreviewFallsBackToTheIconNameWithoutAFormName() {
        let named = makeViewModel(currentIconId: Constants.salad, name: Constants.groceries)
        let unnamed = makeViewModel(currentIconId: Constants.salad, name: " ")

        XCTAssertEqual(named.previewName, Constants.groceries)
        XCTAssertEqual(unnamed.previewName, unnamed.iconName(for: Constants.salad))
        XCTAssertNotEqual(unnamed.previewName, Constants.salad)
    }

    // MARK: - Sections

    func testSectionsAreSuggestedRecentThenCatalogue() throws {
        let recent = ["coffee", "car", "pill", "house", "gift", "taxi"]
        let viewModel = makeViewModel(currentIconId: Constants.salad, recentIconIds: recent)

        viewModel.load()

        let kinds = viewModel.sections.map(\.kind)
        XCTAssertEqual(kinds.first, .suggested)
        XCTAssertEqual(kinds.dropFirst().first, .recentlyUsed)
        XCTAssertEqual(Array(kinds.dropFirst(2)), IconPickerSectionOrder.category.sections.map { .catalog($0) })
        XCTAssertTrue(try XCTUnwrap(viewModel.sections.first).iconIds.contains(Constants.salad))
        XCTAssertEqual(viewModel.sections[1].iconIds, Array(recent.prefix(IconPickerViewModel.columns)))
        XCTAssertEqual(viewModel.activeChip, .suggested)
        XCTAssertFalse(viewModel.chipSections.contains { $0.kind == .recentlyUsed })
    }

    func testRecentlyUsedDropsIdsOutsideTheCatalogue() {
        let viewModel = makeViewModel(
            currentIconId: Constants.salad,
            recentIconIds: ["not-an-icon", "coffee", "car"]
        )

        viewModel.load()

        let recentlyUsed = viewModel.sections.first { $0.kind == .recentlyUsed }
        XCTAssertEqual(recentlyUsed?.iconIds, ["coffee", "car"])
    }

    func testEveryOrderListsEachSectionOnce() {
        for order in [IconPickerSectionOrder.category, .account] {
            XCTAssertEqual(order.sections.count, IconSection.allCases.count)
            XCTAssertEqual(Set(order.sections), Set(IconSection.allCases))
        }
    }

    func testCategoryOrderEndsAndAccountOrderStartsWithFinanceAndBrands() {
        let category = IconPickerSectionOrder.category.sections
        let account = IconPickerSectionOrder.account.sections

        XCTAssertEqual(category.first, .food)
        XCTAssertEqual(Array(category.suffix(2)), [.finance, .brands])
        XCTAssertEqual(Array(account.prefix(2)), [.finance, .brands])
        XCTAssertEqual(Array(account.dropFirst(2)), Array(category.dropLast(2)))
    }

    func testAccountOrderDrivesSectionsAndChips() {
        let viewModel = makeViewModel(currentIconId: Constants.salad, sectionOrder: .account)

        viewModel.load()

        XCTAssertEqual(
            viewModel.chipSections.map(\.kind),
            [.suggested] + IconPickerSectionOrder.account.sections.map { .catalog($0) }
        )
    }

    // MARK: - Suggestions

    func testEmptyNameSuggestsFromTheFallbackName() {
        let viewModel = makeViewModel(currentIconId: Constants.car, name: " ", suggestionFallbackName: Constants.groceries)

        viewModel.load()

        XCTAssertEqual(viewModel.sections.first?.kind, .suggested)
        XCTAssertTrue(viewModel.sections.first?.iconIds.contains(Constants.salad) == true)
    }

    func testANameIsPreferredToTheFallbackName() {
        let request = IconPickerRequest(currentIconId: Constants.car, name: "Fuel", suggestionFallbackName: Constants.groceries)

        XCTAssertEqual(request.suggestionName, "Fuel")
    }

    func testNoNameAndNoFallbackHidesSuggestedAndHighlightsTheFirstChip() {
        let viewModel = makeViewModel(currentIconId: Constants.car, name: "", recentIconIds: ["coffee"])

        viewModel.load()

        XCTAssertFalse(viewModel.sections.contains { $0.kind == .suggested })
        XCTAssertEqual(viewModel.sections.first?.kind, .recentlyUsed)
        XCTAssertEqual(viewModel.activeChip, viewModel.chipSections.first?.kind)
        XCTAssertEqual(viewModel.activeChip, .catalog(.food))
    }

    func testNameWithoutMatchesHidesSuggested() {
        let viewModel = makeViewModel(currentIconId: Constants.car, name: "Qwxzv", suggestionFallbackName: Constants.groceries)

        viewModel.load()

        XCTAssertFalse(viewModel.sections.contains { $0.kind == .suggested })
    }

    func testRowsHoldAtMostOneLineOfTilesWithUniqueIds() {
        let viewModel = makeViewModel(currentIconId: Constants.salad)
        viewModel.load()

        let rows = viewModel.sections.flatMap(\.rows)
        XCTAssertTrue(rows.allSatisfy { (1...IconPickerViewModel.columns).contains($0.iconIds.count) })
        XCTAssertEqual(Set(rows.map(\.id)).count, rows.count)
    }

    func testScrollsToTheCurrentIconOnlyWhenTheTopSectionsDontShowIt() throws {
        let shown = makeViewModel(currentIconId: Constants.salad)
        shown.load()
        XCTAssertNil(shown.initialScrollTarget)

        let hidden = makeViewModel(currentIconId: Constants.car)
        hidden.load()
        let target = try XCTUnwrap(hidden.initialScrollTarget)
        let row = hidden.sections.flatMap(\.rows).first { $0.id == target }
        XCTAssertEqual(row?.iconIds.contains(Constants.car), true)
    }

    // MARK: - Search

    func testSearchShowsOneRankedGridWithACount() {
        let viewModel = makeViewModel(currentIconId: Constants.salad)
        viewModel.load()

        viewModel.searchText = " car "

        XCTAssertTrue(viewModel.isSearching)
        XCTAssertGreaterThan(viewModel.searchResultCount, IconPickerViewModel.columns)
        XCTAssertEqual(viewModel.searchResults.first?.iconIds.first, Constants.car)
        XCTAssertEqual(viewModel.searchResults.flatMap(\.iconIds).count, viewModel.searchResultCount)
    }

    func testSearchWithoutMatchesIsEmptyAndClearingEndsSearch() {
        let viewModel = makeViewModel(currentIconId: Constants.salad)

        viewModel.searchText = "qwxzv"
        XCTAssertTrue(viewModel.isSearching)
        XCTAssertEqual(viewModel.searchResultCount, 0)

        viewModel.searchText = ""
        XCTAssertFalse(viewModel.isSearching)
        XCTAssertEqual(viewModel.searchResults, [])
    }

    func testSearchDoesNotChangeTheSelection() {
        let viewModel = makeViewModel(currentIconId: Constants.salad)

        viewModel.searchText = "car"

        XCTAssertEqual(viewModel.selectedIconId, Constants.salad)
        XCTAssertFalse(viewModel.isConfirmEnabled)
    }

    // MARK: - Constants

    private enum Constants {
        static let salad = "salad"
        static let car = "car"
        static let groceries = "Groceries"
        static let english = "en"
    }
}

// MARK: - Private Methods

private extension IconPickerViewModelTests {
    func makeViewModel(
        currentIconId: String,
        name: String = Constants.groceries,
        suggestionFallbackName: String? = nil,
        recentIconIds: [String] = [],
        sectionOrder: IconPickerSectionOrder = .category
    ) -> IconPickerViewModel {
        IconPickerViewModel(
            request: IconPickerRequest(
                currentIconId: currentIconId,
                name: name,
                suggestionFallbackName: suggestionFallbackName,
                recentIconIds: recentIconIds,
                sectionOrder: sectionOrder,
                language: Constants.english
            ),
            suggester: IconSuggester(search: .shared)
        )
    }
}
