import CoreDomain
import Foundation
import TransactionsApi

final class FakeLearnMerchantCategoryUseCase: LearnMerchantCategoryUseCase {
    /// The category each merchant maps to now, by merchant as sent.
    var current: [String: String] = [:]
    var proposalError: Error?
    var rememberError: Error?
    private(set) var remembered: [MerchantCategoryProposal] = []

    func proposal(
        merchant: String,
        categoryId: String
    ) async throws -> MerchantCategoryProposal? {
        if let proposalError { throw proposalError }
        guard current[merchant] != categoryId else { return nil }
        return MerchantCategoryProposal(merchant: merchant, categoryId: categoryId, currentCategoryId: current[merchant])
    }

    func remember(_ proposal: MerchantCategoryProposal) async throws {
        if let rememberError { throw rememberError }
        remembered.append(proposal)
    }
}
