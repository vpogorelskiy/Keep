import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi

public struct LearnMerchantCategoryUseCaseImpl: LearnMerchantCategoryUseCase {
    // MARK: - Constructors

    public init(repository: MerchantCategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func proposal(
        merchant: String,
        categoryId: String
    ) async throws -> MerchantCategoryProposal? {
        guard MerchantKey.id(for: merchant) != nil, !categoryId.isEmpty else { return nil }
        let current = try await repository.getMerchantCategory(merchant: merchant)
        guard current?.categoryId != categoryId else { return nil }
        return MerchantCategoryProposal(merchant: merchant, categoryId: categoryId, currentCategoryId: current?.categoryId)
    }

    public func remember(_ proposal: MerchantCategoryProposal) async throws {
        guard let mapping = MerchantCategory(merchant: proposal.merchant, categoryId: proposal.categoryId) else {
            Logger.shared.error("[LearnMerchantCategory] Empty merchant; nothing to remember")
            return
        }
        try await repository.saveMerchantCategory(mapping)
        Logger.shared.info("[LearnMerchantCategory] Merchant \(mapping.id) → category \(mapping.categoryId)")
    }

    // MARK: - Private Variables

    private let repository: MerchantCategoryRepository
}
