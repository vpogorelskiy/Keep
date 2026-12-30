import CoreDomain
import Foundation

// MARK: - Default data seeds

extension LocalStoreHydrationService {
    struct LocalizedName: Decodable {
        let translations: [String: String]

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            translations = try container.decode([String: String].self)
        }

        /// The name in the first preferred language this entry has, else English (see `SeedLanguage`).
        func resolved(for preferences: [String]) -> String {
            let language = SeedLanguage.resolve(preferences: preferences, available: Set(translations.keys))
            return translations[language] ?? translations[SeedLanguage.fallback] ?? translations.values.first ?? ""
        }
    }

    struct CategorySeed: Decodable {
        let id: String
        let name: LocalizedName
        let parentCategoryId: String?
        let icon: String?
        let type: CategoryType

        func toCategory(languages: [String]) -> SpendingCategory {
            SpendingCategory(
                id: id,
                name: name.resolved(for: languages),
                parentCategoryId: parentCategoryId,
                icon: icon,
                type: type
            )
        }
    }

    struct AccountSeed: Decodable {
        let id: String
        let name: LocalizedName
        let type: AccountType
        let icon: String?

        func toAccount(
            languages: [String],
            currencyCode: String
        ) -> Account {
            Account(id: id, name: name.resolved(for: languages), type: type, currencyCode: currencyCode, icon: icon)
        }
    }
}
