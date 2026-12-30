import CoreDomain
import Foundation
import TestSupport

final class FakeMerchantCategoryRepository: MerchantCategoryRepository {
    // MARK: - Public Variables

    var stored: [MerchantCategory] = []
    var saveError: Error?
    private(set) var saved: [MerchantCategory] = []

    func merchantCategoriesUpdates() -> AsyncStream<[MerchantCategory]> { .just(stored) }

    // MARK: - Public Methods

    func getMerchantCategories() async throws -> [MerchantCategory] { stored }
    func deleteMerchantCategory(id: String) async throws {}

    func getMerchantCategory(merchant: String) async throws -> MerchantCategory? {
        stored.first { $0.id == MerchantKey.id(for: merchant) }
    }

    func saveMerchantCategory(_ mapping: MerchantCategory) async throws {
        if let saveError { throw saveError }
        saved.append(mapping)
    }
}
