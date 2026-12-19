import Analytics
import Assets
import CoreUI
import CategoriesApi
@testable import Categories
import CoreDomain
import XCTest

@MainActor
final class CategoryDeletionViewModelTests: XCTestCase {
    // MARK: - Public Methods

    func testLoadPreselectsParentAndMoves() async {
        let viewModel = makeViewModel(preview: preview(defaultDestinationId: "parent"))

        await viewModel.load()

        XCTAssertEqual(viewModel.destinationId, "parent")
        XCTAssertTrue(viewModel.movesTransactions)
        XCTAssertTrue(viewModel.canDelete)
        XCTAssertEqual(viewModel.destinationName, "Parent")
    }

    func testRootWithoutDefaultStartsUncategorized() async {
        let viewModel = makeViewModel(preview: preview(defaultDestinationId: nil))

        await viewModel.load()

        XCTAssertFalse(viewModel.movesTransactions)
        XCTAssertTrue(viewModel.canDelete)
    }

    func testMoveWithoutDestinationCannotDelete() async {
        let viewModel = makeViewModel(preview: preview(defaultDestinationId: nil))
        await viewModel.load()

        viewModel.chooseMoveTransactions()
        await viewModel.delete()

        XCTAssertFalse(viewModel.canDelete)
        XCTAssertTrue(useCase.executedDestinations.isEmpty)
    }

    func testLeaveUncategorizedSendsNoDestination() async {
        let viewModel = makeViewModel(preview: preview(defaultDestinationId: "parent"))
        await viewModel.load()

        viewModel.leaveUncategorized()
        await viewModel.delete()

        XCTAssertEqual(useCase.executedDestinations, [nil])
        XCTAssertTrue(viewModel.didDelete)
    }

    func testSelectedDestinationIsSentAndUndoOffered() async {
        let viewModel = makeViewModel(preview: preview(defaultDestinationId: nil))
        await viewModel.load()

        viewModel.selectDestination(id: "other")
        await viewModel.delete()

        XCTAssertEqual(useCase.executedDestinations, ["other"])
        XCTAssertEqual(feedback.toast?.actionTitle, Strings.Categories.undo)
    }

    func testKnownFailureShowsItsMessageAndKeepsSheetOpen() async {
        let viewModel = makeViewModel(preview: preview(defaultDestinationId: "parent"))
        await viewModel.load()
        useCase.executeError = CategoryDeletionFailure.operationInProgress

        await viewModel.delete()

        XCTAssertEqual(viewModel.errorMessage, Strings.Categories.deleteErrorBusy)
        XCTAssertFalse(viewModel.didDelete)
        XCTAssertFalse(viewModel.isDeleting)
        XCTAssertNil(feedback.toast)
    }

    func testUnknownFailureShowsGenericMessage() async {
        let viewModel = makeViewModel(preview: preview(defaultDestinationId: "parent"))
        await viewModel.load()
        useCase.executeError = NSError(domain: "storage", code: 1)

        await viewModel.delete()

        XCTAssertEqual(viewModel.errorMessage, Strings.Categories.deleteErrorGeneric)
    }

    func testPreviewFailureShowsLoadMessage() async {
        let viewModel = makeViewModel(preview: nil)

        await viewModel.load()

        XCTAssertEqual(viewModel.errorMessage, Strings.Categories.deleteErrorLoad)
        XCTAssertFalse(viewModel.canDelete)
    }

    // MARK: - Private Variables

    private let useCase = StubCategoryDeletionUseCase()
    private lazy var feedback = CategoryDeletionFeedback(deps: StubFeedbackDeps(deletionUseCase: useCase))
}

// MARK: - Private Methods

private extension CategoryDeletionViewModelTests {
    func makeViewModel(preview: CategoryDeletionPreview?) -> CategoryDeletionViewModel {
        useCase.previewResult = preview
        return CategoryDeletionViewModel(
            deps: StubViewModelDeps(deletionUseCase: useCase, feedback: feedback),
            categoryId: "category"
        )
    }

    func preview(defaultDestinationId: String?) -> CategoryDeletionPreview {
        CategoryDeletionPreview(
            category: SpendingCategory(id: "category", name: "Category"),
            subcategoryCount: 0,
            transactionCount: 2,
            destinations: [
                SpendingCategory(id: "parent", name: "Parent"),
                SpendingCategory(id: "other", name: "Other")
            ],
            defaultDestinationId: defaultDestinationId
        )
    }
}

@MainActor
final class CategoryDeletionFeedbackTests: XCTestCase {
    // MARK: - Public Methods

    func testShowDeletedOffersUndoNamingTheCategory() {
        feedback.showDeleted(snapshot)

        XCTAssertEqual(feedback.toast?.message, Strings.Categories.deleted("Housing"))
        XCTAssertEqual(feedback.toast?.actionTitle, Strings.Categories.undo)
    }

    func testUndoActionPassesTheSnapshot() async {
        feedback.showDeleted(snapshot)

        feedback.toast?.action?()
        await waitForUndoCalls(1)

        XCTAssertEqual(useCase.undoneCategoryIds, ["housing"])
    }

    func testFailedUndoKeepsUndoAvailableAndCanBeRetried() async {
        useCase.undoError = CategoryDeletionFailure.operationInProgress
        feedback.showDeleted(snapshot)
        let firstToast = feedback.toast

        firstToast?.action?()
        await waitForUndoCalls(1)
        await waitForToast(differentFrom: firstToast)

        XCTAssertEqual(feedback.toast?.message, Strings.Categories.deleteErrorBusy)
        XCTAssertEqual(feedback.toast?.actionTitle, Strings.Categories.undo)

        useCase.undoError = nil
        feedback.toast?.action?()
        await waitForUndoCalls(2)

        XCTAssertEqual(useCase.undoneCategoryIds, ["housing", "housing"])
    }

    func testUnknownUndoFailureShowsGenericMessage() async {
        useCase.undoError = NSError(domain: "storage", code: 1)
        feedback.showDeleted(snapshot)
        let firstToast = feedback.toast

        firstToast?.action?()
        await waitForToast(differentFrom: firstToast)

        XCTAssertEqual(feedback.toast?.message, Strings.Categories.deleteErrorUndo)
    }

    // MARK: - Private Variables

    private let useCase = StubCategoryDeletionUseCase()
    private lazy var feedback = CategoryDeletionFeedback(deps: StubFeedbackDeps(deletionUseCase: useCase))
    private let snapshot = CategoryDeletionSnapshot(
        category: SpendingCategory(id: "housing", name: "Housing"),
        categories: [SpendingCategory(id: "housing", name: "Housing")],
        transactionCategoryIds: [:],
        destinationId: nil
    )

    // MARK: - Constants

    private enum Constants {
        static let attempts = 200
        static let pollInterval: UInt64 = 10_000_000
    }
}

// MARK: - Private Methods

private extension CategoryDeletionFeedbackTests {
    func waitForUndoCalls(_ count: Int) async {
        for _ in 0..<Constants.attempts where useCase.undoneCategoryIds.count < count {
            try? await Task.sleep(nanoseconds: Constants.pollInterval)
        }
    }

    func waitForToast(differentFrom toast: Toast?) async {
        for _ in 0..<Constants.attempts where feedback.toast == toast {
            try? await Task.sleep(nanoseconds: Constants.pollInterval)
        }
    }
}

// MARK: - Stubs

@MainActor
private final class StubCategoryDeletionUseCase: CategoryDeletionUseCase {
    // MARK: - Public Variables

    var previewResult: CategoryDeletionPreview?
    var executeError: Error?
    var undoError: Error?
    private(set) var executedDestinations: [String?] = []
    private(set) var undoneCategoryIds: [String] = []

    // MARK: - Public Methods

    func preview(id: String) async throws -> CategoryDeletionPreview {
        guard let previewResult else { throw NSError(domain: "preview", code: 1) }
        return previewResult
    }

    func execute(id: String, destinationId: String?) async throws -> CategoryDeletionSnapshot {
        if let executeError { throw executeError }
        executedDestinations.append(destinationId)
        let category = SpendingCategory(id: id, name: "Category")
        return CategoryDeletionSnapshot(
            category: category,
            categories: [category],
            transactionCategoryIds: [:],
            destinationId: destinationId
        )
    }

    func undo(_ snapshot: CategoryDeletionSnapshot) async throws {
        undoneCategoryIds.append(snapshot.category.id)
        if let undoError { throw undoError }
    }
}

private struct StubViewModelDeps: CategoryDeletionViewModelDeps {
    let deletionUseCase: CategoryDeletionUseCase
    let feedback: CategoryDeletionFeedback
    let analytics: any AnalyticsService = NoOpAnalyticsService()
}

private struct StubFeedbackDeps: CategoryDeletionFeedbackDeps {
    let deletionUseCase: CategoryDeletionUseCase
    let analytics: any AnalyticsService = NoOpAnalyticsService()
}
