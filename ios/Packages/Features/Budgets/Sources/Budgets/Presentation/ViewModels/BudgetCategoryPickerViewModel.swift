import Analytics
import CategoriesApi
import CoreDomain
import CoreUtilities
import Foundation

/// Multi-select of expense top-level categories that aren't in the plan yet.
@MainActor
final class BudgetCategoryPickerViewModel: ObservableObject {
    // MARK: - Public Variables

    @Published private(set) var categories: [SpendingCategory] = []
    @Published private(set) var selectedIds: [String] = []
    @Published private(set) var isLoaded = false

    // MARK: - Constructors

    init(
        getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase,
        analytics: any AnalyticsService,
        excludedCategoryIds: Set<String>
    ) {
        self.getTopLevelCategoriesUseCase = getTopLevelCategoriesUseCase
        self.analytics = analytics
        self.excludedCategoryIds = excludedCategoryIds
    }

    // MARK: - Public Methods

    func load() async {
        do {
            categories = try await getTopLevelCategoriesUseCase.execute()
                .filter { $0.type == .expense && !excludedCategoryIds.contains($0.id) }
            isLoaded = true
        } catch is CancellationError {
            Logger.shared.info("Budget category picker: load cancelled")
        } catch {
            // No load-error UI is decided (task notes): the list stays empty and the editor is unchanged.
            Logger.shared.error("Budget category picker: failed to load categories: \(error)")
            analytics.trackError(layer: .presentation, error: error, entityType: .category, operation: .read)
            isLoaded = true
        }
    }

    func toggle(_ id: String) {
        if selectedIds.contains(id) {
            selectedIds.removeAll { $0 == id }
        } else {
            selectedIds.append(id)
        }
    }

    // MARK: - Private Variables

    private let getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase
    private let analytics: any AnalyticsService
    private let excludedCategoryIds: Set<String>
}
