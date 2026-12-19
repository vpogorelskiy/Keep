import Analytics
import Assets
import CategoriesApi
import CoreUI
import CoreUtilities
import Foundation

@MainActor
protocol CategoryDeletionFeedbackDeps {
    var deletionUseCase: CategoryDeletionUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// The Undo toast after a category deletion. One shared instance, because deletion can start on the
/// Edit form, which closes, while the toast belongs to the Categories list underneath.
@MainActor
final class CategoryDeletionFeedback: ObservableObject {
    typealias Deps = CategoryDeletionFeedbackDeps

    // MARK: - Public Variables

    @Published var toast: Toast?

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    func showDeleted(_ snapshot: CategoryDeletionSnapshot) {
        toast = undoToast(
            message: Strings.Categories.deleted(snapshot.category.name),
            systemImage: Icons.Categories.delete,
            snapshot: snapshot
        )
    }

    // MARK: - Private Variables

    private let deps: Deps

    // MARK: - Constants

    private enum Constants {
        static let undoDuration: TimeInterval = 6
    }
}

// MARK: - Private Methods

private extension CategoryDeletionFeedback {
    func undoToast(
        message: String,
        systemImage: String?,
        snapshot: CategoryDeletionSnapshot
    ) -> Toast {
        Toast(
            message: message,
            systemImage: systemImage,
            actionTitle: Strings.Categories.undo,
            actionAccessibilityIdentifier: UITestIdentifiers.Categories.undoButton,
            duration: Constants.undoDuration
        ) { [weak self] in
            self?.undo(snapshot)
        }
    }

    /// A failed Undo offers Undo again: restoring is idempotent, so a retry finishes what's left.
    func undo(_ snapshot: CategoryDeletionSnapshot) {
        Task {
            do {
                try await deps.deletionUseCase.undo(snapshot)
            } catch {
                Logger.shared.error("Failed to undo category deletion: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .category, operation: .write)
                toast = undoToast(
                    message: CategoryDeletionFailure.userMessage(for: error, fallback: Strings.Categories.deleteErrorUndo),
                    systemImage: nil,
                    snapshot: snapshot
                )
            }
        }
    }
}
