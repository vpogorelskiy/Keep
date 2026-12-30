#if canImport(SkipFuse)
import SkipFuse
#endif
import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUtilities
import Foundation
import Observation

@MainActor
protocol CategoryDeletionViewModelDeps {
    var deletionUseCase: CategoryDeletionUseCase { get }
    var feedback: CategoryDeletionFeedback { get }
    var analytics: any AnalyticsService { get }
}

/// The Delete Category sheet: what goes with the category, where its transactions move, and the
/// deletion itself. Success hands the snapshot to `CategoryDeletionFeedback` for Undo.
@MainActor
@Observable
final class CategoryDeletionViewModel {
    typealias Deps = CategoryDeletionViewModelDeps

    // MARK: - Public Variables

    private(set) var preview: CategoryDeletionPreview?
    private(set) var errorMessage: String?
    private(set) var isDeleting = false
    private(set) var didDelete = false
    private(set) var destinationId: String?
    private(set) var movesTransactions = true

    var destinationName: String? {
        preview?.destinations.first { $0.id == destinationId }?.name
    }

    var canDelete: Bool {
        preview != nil && !isDeleting && (!movesTransactions || destinationId != nil)
    }

    // MARK: - Constructors

    init(
        deps: Deps,
        categoryId: String
    ) {
        self.deps = deps
        self.categoryId = categoryId
    }

    // MARK: - Public Methods

    func load() async {
        do {
            let result = try await deps.deletionUseCase.preview(id: categoryId)
            preview = result
            destinationId = result.defaultDestinationId
            movesTransactions = result.defaultDestinationId != nil
            errorMessage = nil
        } catch {
            Logger.shared.error("Failed to load category deletion preview: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .category, operation: .read)
            errorMessage = CategoryDeletionFailure.userMessage(for: error, fallback: Strings.Categories.deleteErrorLoad)
        }
    }

    func chooseMoveTransactions() {
        movesTransactions = true
    }

    func selectDestination(id: String) {
        destinationId = id
        movesTransactions = true
    }

    func leaveUncategorized() {
        movesTransactions = false
    }

    func delete() async {
        guard canDelete else { return }
        isDeleting = true
        errorMessage = nil
        defer { isDeleting = false }
        do {
            let snapshot = try await deps.deletionUseCase.execute(
                id: categoryId,
                destinationId: movesTransactions ? destinationId : nil
            )
            deps.feedback.showDeleted(snapshot)
            didDelete = true
        } catch {
            Logger.shared.error("Failed to delete category: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .category, operation: .delete)
            errorMessage = CategoryDeletionFailure.userMessage(for: error, fallback: Strings.Categories.deleteErrorGeneric)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let categoryId: String
}
