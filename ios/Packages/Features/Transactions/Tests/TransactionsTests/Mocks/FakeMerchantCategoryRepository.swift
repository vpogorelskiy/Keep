import Combine
import CoreDomain
import Foundation

final class FakeMerchantCategoryRepository: MerchantCategoryRepository {
    // MARK: - Public Variables

    var stored: [MerchantCategory] = []
    var saveError: Error?
    private(set) var saved: [MerchantCategory] = []

    var merchantCategoriesPublisher: AnyPublisher<[MerchantCategory], Never> { Just(stored).eraseToAnyPublisher() }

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
