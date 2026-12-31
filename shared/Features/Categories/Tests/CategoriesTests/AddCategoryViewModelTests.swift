import XCTest
import CoreDomain
import CategoriesApi
import Icons
import TestSupport
@testable import Categories

@MainActor
final class AddCategoryViewModelTests: XCTestCase {
    var sut: AddCategoryViewModel!
    var mockRepository: MockCategoryRepository!
    var mockRecordIconUsage: MockRecordIconUsageUseCase!
    /// The screens' `.task`s, which follow the categories.
    var followingTasks: [Task<Void, Never>] = []

    override func setUp() async throws {
        try await super.setUp()
        mockRepository = MockCategoryRepository()
        mockRecordIconUsage = MockRecordIconUsageUseCase()
        sut = AddCategoryViewModel(deps: makeDeps())
    }

    override func tearDown() async throws {
        followingTasks.forEach { $0.cancel() }
        sut = nil
        mockRepository = nil
        try await super.tearDown()
    }

    // MARK: - Initial State Tests

    func testInitialStateIsEditing() {
        // Then
        XCTAssertEqual(sut.state, .editing)
        XCTAssertTrue(sut.name.isEmpty)
        XCTAssertNil(sut.selectedParentCategoryId)
        XCTAssertFalse(sut.isSubcategory)
    }

    func testInitialFormIsInvalid() {
        // Then
        XCTAssertFalse(sut.isFormValid)
    }

    // MARK: - Form Validation Tests

    func testIsFormValidReturnsTrueWhenNameIsNotEmpty() {
        // Given
        sut.name = "Food"

        // Then
        XCTAssertTrue(sut.isFormValid)
    }

    func testIsFormValidReturnsFalseWhenNameIsEmpty() {
        // Given
        sut.name = ""

        // Then
        XCTAssertFalse(sut.isFormValid)
    }

    func testIsFormValidReturnsFalseWhenNameIsWhitespace() {
        // Given
        sut.name = "   "

        // Then
        XCTAssertFalse(sut.isFormValid)
    }

    func testIsSubcategoryReturnsTrueWhenParentIsSelected() {
        // Given
        sut.selectedParentCategoryId = "parent-1"

        // Then
        XCTAssertTrue(sut.isSubcategory)
    }

    func testIsSubcategoryReturnsFalseWhenNoParent() {
        // Given
        sut.selectedParentCategoryId = nil

        // Then
        XCTAssertFalse(sut.isSubcategory)
    }

    // MARK: - Load Category Tests

    func testLoadCategoryPopulatesFormFields() {
        // Given
        let category = SpendingCategory(
            id: "cat-1",
            name: "Food",
            parentCategoryId: "parent-1",
            icon: "fork.knife"
        )

        // When
        sut.loadCategory(category)

        // Then
        XCTAssertEqual(sut.name, "Food")
        XCTAssertEqual(sut.selectedParentCategoryId, "parent-1")
        XCTAssertEqual(sut.selectedIcon, "fork.knife")
    }

    func testLoadCategoryHandlesTopLevelCategory() {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")

        // When
        sut.loadCategory(category)

        // Then
        XCTAssertNil(sut.selectedParentCategoryId)
        XCTAssertFalse(sut.isSubcategory)
    }

    // MARK: - Save Tests

    func testSaveCreatesNewCategory() async {
        // Given
        sut.name = "Food"
        sut.selectedIcon = "fork.knife"

        // When
        sut.save()
        
        // Wait for async operation
        try? await Task.sleep(nanoseconds: 200_000_000) // 0.2 seconds

        // Then
        XCTAssertEqual(mockRepository.createdCategories.count, 1)
        XCTAssertEqual(mockRepository.createdCategories.first?.name, "Food")
        XCTAssertEqual(mockRepository.createdCategories.first?.type, .expense)
    }

    func testSaveUpdatesExistingCategory() async {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]
        sut.loadCategory(category)
        sut.name = "Food & Dining"

        // When
        sut.save()
        
        // Wait for async operation
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        XCTAssertEqual(mockRepository.updatedCategories.count, 1)
        XCTAssertEqual(mockRepository.updatedCategories.first?.name, "Food & Dining")
    }

    func testSaveSetsSavingState() {
        // Given
        sut.name = "Food"

        // When
        sut.save()

        // Then
        XCTAssertTrue(sut.state.isSaving)
    }

    func testSaveSetsSavedStateOnSuccess() async {
        // Given
        sut.name = "Food"

        // When
        sut.save()
        
        // Wait for async operation
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        XCTAssertTrue(sut.state.isSaved)
    }

    func testSaveSetsErrorStateOnFailure() async {
        // Given
        sut.name = "Food"
        mockRepository.shouldThrowError = true
        mockRepository.error = CategoryError.invalidName

        // When
        sut.save()
        
        // Wait for async operation
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        if case .error(let message) = sut.state {
            XCTAssertFalse(message.isEmpty)
        } else {
            XCTFail("Expected error state, got \(sut.state)")
        }
    }

    func testSaveDoesNotCreateWhenFormIsInvalid() async {
        // Given
        sut.name = "" // Invalid

        // When
        sut.save()
        
        // Wait for async operation
        try? await Task.sleep(nanoseconds: 200_000_000)

        // Then
        XCTAssertEqual(mockRepository.createdCategories.count, 0)
        if case .error = sut.state {
            // Expected
        } else {
            XCTFail("Expected error state for invalid form")
        }
    }

    // MARK: - Reset Form Tests

    func testResetFormClearsAllFields() {
        // Given
        sut.name = "Food"
        sut.selectedParentCategoryId = "parent-1"
        sut.selectedIcon = "car"

        // When
        sut.resetForm()

        // Then
        XCTAssertTrue(sut.name.isEmpty)
        XCTAssertNil(sut.selectedParentCategoryId)
        XCTAssertEqual(sut.selectedIcon, "folder")
        XCTAssertEqual(sut.state, .editing)
    }

    // MARK: - Load Available Parent Categories Tests

    func testLoadAvailableParentCategories() async {
        // Given
        let parent1 = SpendingCategory(id: "parent-1", name: "Food")
        let parent2 = SpendingCategory(id: "parent-2", name: "Transport")
        mockRepository.categories = [parent1, parent2]

        // When
        await waitUntilCategoriesLoaded(in: sut)
        sut.loadAvailableParentCategories()

        // Then
        XCTAssertEqual(sut.availableParentCategories.count, 2)
    }

    func testLoadAvailableParentCategoriesExcludesEditingCategory() async {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        sut.loadCategory(category)
        
        let parent1 = SpendingCategory(id: "parent-1", name: "Food")
        let parent2 = SpendingCategory(id: "cat-1", name: "Current Category") // Same ID as editing
        mockRepository.categories = [parent1, parent2]

        // When
        await waitUntilCategoriesLoaded(in: sut)
        sut.loadAvailableParentCategories()

        // Then
        XCTAssertEqual(sut.availableParentCategories.count, 1)
        XCTAssertFalse(sut.availableParentCategories.contains { $0.id == "cat-1" })
    }

    // MARK: - 2-Level Hierarchy (canChooseParent) Tests

    func testCanChooseParentTrueForNewCategory() async {
        // Given - a brand-new category (no editing id)
        mockRepository.categories = [SpendingCategory(id: "p", name: "Food")]
        await waitUntilCategoriesLoaded(in: sut)

        // Then - a new category may always choose a parent
        XCTAssertTrue(sut.canChooseParent)
    }

    func testCanChooseParentFalseWhenEditingCategoryWithChildren() async {
        // Given - editing a root that already has a child (giving it a parent = 3rd level)
        mockRepository.categories = [
            SpendingCategory(id: "p", name: "Food"),
            SpendingCategory(id: "c", name: "Groceries", parentCategoryId: "p")
        ]
        let vm = makeSUT(categoryId: "p")
        await waitUntilCategoriesLoaded(in: vm)

        // Then - it must stay a root
        XCTAssertFalse(vm.canChooseParent)
    }

    func testCanChooseParentTrueWhenEditingLeafCategory() async {
        // Given - editing a leaf child (no children of its own)
        mockRepository.categories = [
            SpendingCategory(id: "p", name: "Food"),
            SpendingCategory(id: "c", name: "Groceries", parentCategoryId: "p")
        ]
        let vm = makeSUT(categoryId: "c")
        await waitUntilCategoriesLoaded(in: vm)

        // Then
        XCTAssertTrue(vm.canChooseParent)
    }

    func testSetSelectedParentIgnoredForCategoryWithChildren() async {
        // Given - editing a root with a child; canChooseParent is false
        mockRepository.categories = [
            SpendingCategory(id: "p", name: "Food"),
            SpendingCategory(id: "c", name: "Groceries", parentCategoryId: "p"),
            SpendingCategory(id: "other", name: "Transport")
        ]
        let vm = makeSUT(categoryId: "p")
        await waitUntilCategoriesLoaded(in: vm)

        // When - attempting to give it a parent
        vm.setSelectedParentCategoryId("other")

        // Then - the demotion is rejected (it stays a root)
        XCTAssertNil(vm.selectedParentCategoryId)
    }

    func testSetSelectedParentSucceedsForLeafCategory() async {
        // Given - editing a leaf child; canChooseParent is true
        mockRepository.categories = [
            SpendingCategory(id: "p1", name: "Food"),
            SpendingCategory(id: "p2", name: "Transport"),
            SpendingCategory(id: "c", name: "Groceries", parentCategoryId: "p1")
        ]
        let vm = makeSUT(categoryId: "c")
        await waitUntilCategoriesLoaded(in: vm)

        // When - moving it under a different root
        vm.setSelectedParentCategoryId("p2")

        // Then
        XCTAssertEqual(vm.selectedParentCategoryId, "p2")
    }

    func testRepositoryUpdatesDoNotOverwriteUnsavedEdits() async {
        mockRepository.categories = [SpendingCategory(id: "food", name: "Food")]
        let vm = makeSUT(categoryId: "food")
        await waitUntilCategoriesLoaded(in: vm)
        vm.name = "Dining"
        vm.selectedIcon = "fork.knife"
        mockRepository.categories.append(SpendingCategory(id: "other", name: "Other"))
        await waitUntil { vm.allCategories.count == 2 }
        XCTAssertEqual(vm.name, "Dining")
        XCTAssertEqual(vm.selectedIcon, "fork.knife")
    }

    func testParentSelectionRejectsSelfChildrenAndOppositeType() async {
        mockRepository.categories = [
            SpendingCategory(id: "food", name: "Food"),
            SpendingCategory(id: "child", name: "Groceries", parentCategoryId: "food"),
            SpendingCategory(id: "income", name: "Salary", type: .income)
        ]
        let vm = makeSUT(categoryId: "food")
        await waitUntilCategoriesLoaded(in: vm)
        for id in ["food", "child", "income", "missing"] {
            vm.setSelectedParentCategoryId(id)
            XCTAssertNil(vm.selectedParentCategoryId)
        }
        XCTAssertEqual(vm.type, .expense)
    }

    func testLeafRejectsOppositeTypeParent() async {
        mockRepository.categories = [
            SpendingCategory(id: "food", name: "Food"),
            SpendingCategory(id: "income", name: "Salary", type: .income)
        ]
        let vm = makeSUT(categoryId: "food")
        await waitUntilCategoriesLoaded(in: vm)
        vm.setSelectedParentCategoryId("income")
        XCTAssertNil(vm.selectedParentCategoryId)
        XCTAssertEqual(vm.type, .expense)
    }

    func testEditingTypeCannotChange() async {
        mockRepository.categories = [SpendingCategory(id: "food", name: "Food")]
        let vm = makeSUT(categoryId: "food")
        await waitUntilCategoriesLoaded(in: vm)
        vm.type = .income
        XCTAssertEqual(vm.type, .expense)
    }

    func testEditingTypeStaysImmutableWithLegacyParentTypeMismatch() async {
        mockRepository.categories = [
            SpendingCategory(id: "parent", name: "Legacy Parent", type: .income),
            SpendingCategory(id: "child", name: "Legacy Child", parentCategoryId: "parent", type: .expense)
        ]
        let vm = makeSUT(categoryId: "child")
        await waitUntilCategoriesLoaded(in: vm)
        XCTAssertEqual(vm.type, .expense)
        XCTAssertEqual(vm.newCategoryShortcutType, .expense)
    }

    func testParentPickerOnlyOffersSameTypeRootsExceptSelf() async {
        mockRepository.categories = [
            SpendingCategory(id: "food", name: "Food"),
            SpendingCategory(id: "other", name: "Other"),
            SpendingCategory(id: "child", name: "Groceries", parentCategoryId: "other"),
            SpendingCategory(id: "income", name: "Salary", type: .income)
        ]
        let vm = makeSUT(categoryId: "food")
        await waitUntilCategoriesLoaded(in: vm)
        XCTAssertEqual(vm.availableParentCategories.map(\.id), ["other"])
    }

    func testBackgroundRepositoryEmissionFillsTheFormOnMainThread() async {
        let (categories, continuation) = AsyncStream.makeStream(of: [SpendingCategory].self)
        let vm = AddCategoryViewModel(
            deps: makeDeps(observeCategoriesUseCase: BackgroundCategoryObservation(stream: categories)),
            categoryId: "food"
        )
        // The screen's `.task`; its loop is main-actor, whatever thread the values arrive on.
        let following = Task { await vm.start() }

        DispatchQueue.global().async {
            continuation.yield([SpendingCategory(id: "food", name: "Food")])
        }
        await waitUntil { vm.name == "Food" }
        following.cancel()
    }

    // MARK: - Loading

    func testStartCancelledBeforeTheFirstValue_LoadsOnTheNextOne() async {
        let categories = AsyncStreamStub<[SpendingCategory]>()
        let vm = AddCategoryViewModel(
            deps: makeDeps(observeCategoriesUseCase: StubbedCategoryObservation(categories: categories)),
            categoryId: "food"
        )
        // A pushed picker covers the form before the categories arrive.
        let covered = Task { await vm.start() }
        await waitUntil { categories.activeStreamCount == 1 }
        covered.cancel()
        await covered.value

        categories.send([SpendingCategory(id: "food", name: "Food")])
        startObserving(vm)

        await waitUntil { vm.name == "Food" }
    }

    func testStartAgainAfterTheLoad_KeepsWhatTheUserEntered() async {
        mockRepository.categories = [SpendingCategory(id: "food", name: "Food")]
        let vm = makeSUT(categoryId: "food")
        let covered = Task { await vm.start() }
        await waitUntil { vm.name == "Food" }
        covered.cancel()
        await covered.value
        vm.name = "Dining"
        mockRepository.categories.append(SpendingCategory(id: "other", name: "Other"))

        startObserving(vm)
        await waitUntil { vm.allCategories.count == 2 }

        XCTAssertEqual(vm.name, "Dining")
    }

    // MARK: - Icon picker

    func testSaveRecordsTheSavedIcon() async {
        sut.name = "Groceries"
        sut.setSelectedIcon("salad")

        sut.save()

        await waitUntil { self.sut.state == .saved }
        XCTAssertEqual(mockRecordIconUsage.recordedIconIds, ["salad"])
    }

    func testFailedSaveDoesNotRecordTheIcon() async {
        mockRepository.shouldThrowError = true
        mockRepository.error = NSError(domain: "test", code: 1)
        sut.name = "Groceries"
        sut.setSelectedIcon("salad")

        sut.save()

        await waitUntil {
            if case .error = self.sut.state { return true }
            return false
        }
        XCTAssertEqual(mockRecordIconUsage.recordedIconIds, [])
    }

    func testIconPickerRequestDescribesASubcategoryForm() async {
        mockRepository.categories = [
            SpendingCategory(id: "food", name: "Food", parentCategoryId: nil, icon: "cutlery", type: .expense),
            SpendingCategory(id: "groceries", name: "Groceries", parentCategoryId: "food", icon: "salad", type: .expense),
            SpendingCategory(id: "cafe", name: "Cafe", parentCategoryId: "food", icon: "coffee", type: .expense),
            SpendingCategory(id: "housing", name: "Housing", parentCategoryId: nil, icon: "house", type: .expense)
        ]
        await waitUntilCategoriesLoaded(in: sut)
        sut.setSelectedParentCategoryId("food")
        sut.name = "Bakery"
        sut.setSelectedIcon("bread")

        let request = sut.iconPickerRequest(recentIconIds: ["car"])

        XCTAssertEqual(request.currentIconId, "bread")
        XCTAssertEqual(request.name, "Bakery")
        XCTAssertEqual(request.subtitle, "Food")
        XCTAssertEqual(request.suggestionContext.parentIconId, "cutlery")
        XCTAssertFalse(request.suggestionContext.isIncome)
        XCTAssertEqual(Set(request.suggestionContext.siblingIconIds), ["salad", "coffee"])
        XCTAssertEqual(request.recentIconIds, ["car"])
        XCTAssertEqual(request.sectionOrder, .category)
    }

    func testIconPickerRequestSuggestsFromTheParentWhileTheNameIsEmpty() async {
        mockRepository.categories = [
            SpendingCategory(id: "food", name: "Food", parentCategoryId: nil, icon: "cutlery", type: .expense)
        ]
        await waitUntilCategoriesLoaded(in: sut)
        sut.setSelectedParentCategoryId("food")

        XCTAssertEqual(sut.iconPickerRequest(recentIconIds: []).suggestionName, "Food")

        sut.name = "Bakery"
        XCTAssertEqual(sut.iconPickerRequest(recentIconIds: []).suggestionName, "Bakery")
    }

    func testIconPickerRequestHasNothingToSuggestFromWithoutNameOrParent() {
        XCTAssertEqual(sut.iconPickerRequest(recentIconIds: []).suggestionName, "")
    }

    func testIconPickerRequestMarksIncomeAndLeavesOutTheEditedCategory() async {
        let salary = SpendingCategory(id: "salary", name: "Salary", parentCategoryId: nil, icon: "cash-in-hand", type: .income)
        let bonus = SpendingCategory(id: "bonus", name: "Bonus", parentCategoryId: nil, icon: "dollar-bag", type: .income)
        mockRepository.categories = [salary, bonus]
        await waitUntilCategoriesLoaded(in: sut)
        sut.loadCategory(salary)

        let request = sut.iconPickerRequest(recentIconIds: [])

        XCTAssertNil(request.subtitle)
        XCTAssertTrue(request.suggestionContext.isIncome)
        XCTAssertEqual(request.suggestionContext.siblingIconIds, ["dollar-bag"])
    }

}

// MARK: - Private Methods

private extension AddCategoryViewModelTests {
    /// Waits until the view model holds the repository's categories, which now arrive asynchronously.
    func waitUntilCategoriesLoaded(in viewModel: AddCategoryViewModel) async {
        startObserving(viewModel)
        let ids = mockRepository.categories.map(\.id)
        await waitUntil { viewModel.allCategories.map(\.id) == ids }
    }

    /// Runs the screen's `.task`, which follows the categories.
    func startObserving(_ viewModel: AddCategoryViewModel) {
        followingTasks.append(Task { await viewModel.start() })
    }

    func makeSUT(categoryId: String?) -> AddCategoryViewModel {
        AddCategoryViewModel(deps: makeDeps(), categoryId: categoryId)
    }

    func makeDeps(observeCategoriesUseCase: ObserveCategoriesUseCase? = nil) -> AddCategoryViewModelDeps {
        TestDeps(
            createCategoryUseCase: CreateCategoryUseCaseImpl(repository: mockRepository),
            updateCategoryUseCase: UpdateCategoryUseCaseImpl(repository: mockRepository),
            observeCategoriesUseCase: observeCategoriesUseCase ?? ObserveCategoriesUseCaseImpl(repository: mockRepository),
            recordIconUsageUseCase: mockRecordIconUsage
        )
    }
}

private struct TestDeps: AddCategoryViewModelDeps {
    let createCategoryUseCase: CreateCategoryUseCase
    let updateCategoryUseCase: UpdateCategoryUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    let recordIconUsageUseCase: RecordIconUsageUseCase
}

private struct StubbedCategoryObservation: ObserveCategoriesUseCase {
    let categories: AsyncStreamStub<[SpendingCategory]>

    func execute() -> AsyncStream<[SpendingCategory]> {
        categories.makeStream()
    }
}

private struct BackgroundCategoryObservation: ObserveCategoriesUseCase {
    let stream: AsyncStream<[SpendingCategory]>

    func execute() -> AsyncStream<[SpendingCategory]> {
        stream
    }
}
