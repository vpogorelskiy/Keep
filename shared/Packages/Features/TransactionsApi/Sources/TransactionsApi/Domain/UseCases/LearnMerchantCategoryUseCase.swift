import CoreDomain
import Foundation

/// What confirming an Apple Pay draft could teach its merchant (ADR 0053).
///
/// It holds the category the user picked, and the one the merchant has now, if any.
public struct MerchantCategoryProposal: Equatable, Sendable {
    // MARK: - Public Variables

    /// The merchant as Wallet sent it.
    public let merchant: String
    public let categoryId: String
    /// The category the merchant maps to now; `nil` when it has none yet.
    public let currentCategoryId: String?

    // MARK: - Constructors

    public init(
        merchant: String,
        categoryId: String,
        currentCategoryId: String?
    ) {
        self.merchant = merchant
        self.categoryId = categoryId
        self.currentCategoryId = currentCategoryId
    }
}

/// Learns Apple Pay merchant → category mappings, only when the user agrees ("Always Use").
public protocol LearnMerchantCategoryUseCase {
    /// Returns what remembering `categoryId` for `merchant` would change, or `nil` when nothing would.
    ///
    /// Nothing changes when the merchant already maps to the category, or is empty. The user is asked
    /// only when there is a proposal.
    func proposal(
        merchant: String,
        categoryId: String
    ) async throws -> MerchantCategoryProposal?

    /// Saves the proposal's mapping, shared with the Space.
    ///
    /// A mapping deleted before is restored.
    func remember(_ proposal: MerchantCategoryProposal) async throws
}
