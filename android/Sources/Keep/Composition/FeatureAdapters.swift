import Assets
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Foundation
import RecurringApi
import StorageApi

// Stand-ins for the use cases of the feature packages that don't build for Android yet. Each one goes when its
// package does, with the screens of that feature (milestone m-8).

struct AndroidGetCategoriesUseCase: GetCategoriesUseCase {
    func execute() async throws -> [SpendingCategory] {
        try await Container.shared.categoryRepository().getCategories()
    }
}

struct AndroidGetTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase {
    func execute() async throws -> [SpendingCategory] {
        try await Container.shared.categoryRepository().getTopLevelCategories()
    }
}

struct AndroidGetSubcategoriesUseCase: GetSubcategoriesUseCase {
    func execute(parentId: String) async throws -> [SpendingCategory] {
        try await Container.shared.categoryRepository().getSubcategories(parentId: parentId)
    }
}

struct AndroidObserveCategoriesUseCase: ObserveCategoriesUseCase {
    func execute() -> AsyncStream<[SpendingCategory]> {
        Container.shared.categoryRepository().categoriesUpdates()
    }
}

/// The bundled currencies, whose rates are all 1.
///
/// TODO(KEEP-146): download the rates as iOS does; until then amounts in other currencies are added up 1:1.
struct AndroidGetCurrenciesUseCase: GetCurrenciesUseCase {
    func execute() async throws -> [Currency] {
        guard let url = AssetsBundle.bundle.url(forResource: "currencies", withExtension: "json") else {
            throw CurrencyListError.resourceNotFound
        }
        return try JSONDecoder().decode([Currency].self, from: Data(contentsOf: url))
    }
}

/// The bundled currencies once: nothing changes them on Android yet.
struct AndroidObserveCurrenciesUseCase: ObserveCurrenciesUseCase {
    func execute() -> AsyncStream<[Currency]> {
        let (stream, continuation) = AsyncStream.makeStream(of: [Currency].self)
        let loading = Task {
            do {
                continuation.yield(try await AndroidGetCurrenciesUseCase().execute())
            } catch is CancellationError {
                // Nobody is listening any more.
            } catch {
                Logger.shared.error("[Currencies] reading the bundled list failed: \(error)")
            }
        }
        continuation.onTermination = { _ in loading.cancel() }
        return stream
    }
}

/// No recurring rules: Android neither makes nor runs them yet.
struct AndroidGetRecurringRulesUseCase: GetRecurringRulesUseCase {
    func execute() async throws -> RecurringRuleList {
        .empty
    }

    func execute(id: String) async throws -> RecurringRule? {
        nil
    }
}

enum CurrencyListError: Error {
    case resourceNotFound
}
