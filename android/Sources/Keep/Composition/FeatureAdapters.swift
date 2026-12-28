import AccountsApi
import Assets
import CategoriesApi
import CoreDomain
import CurrenciesApi
import FactoryKit
import Foundation
import RecurringApi
import StorageApi

// Stand-ins for the use cases of the feature packages that don't build for Android yet. Each one goes when its
// package does, with the screens of that feature (milestone m-8).

struct AndroidGetAccountsUseCase: GetAccountsUseCase {
    func execute() async throws -> [Account] {
        try await Container.shared.accountRepository().getAccounts()
    }
}

struct AndroidGetCategoriesUseCase: GetCategoriesUseCase {
    func execute() async throws -> [SpendingCategory] {
        try await Container.shared.categoryRepository().getCategories()
    }
}

/// The bundled currencies, without the device's custom rates: nothing sets them on Android yet.
struct AndroidGetCurrenciesUseCase: GetCurrenciesUseCase {
    func execute() async throws -> [Currency] {
        guard let url = AssetsBundle.bundle.url(forResource: "currencies", withExtension: "json") else {
            throw CurrencyListError.resourceNotFound
        }
        return try JSONDecoder().decode([Currency].self, from: Data(contentsOf: url))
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
