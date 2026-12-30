import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi
import WalletPaymentsApi

/// The question whether an account should take an Apple Pay card's payments from now on.
///
/// It is asked after the payment's draft is confirmed with another account than its card's.
struct CardAccountPrompt: Equatable, Identifiable {
    var id: String { cardName + accountId }
    let cardName: String
    let accountId: String
    let accountName: String
}

/// The question whether a merchant's next Apple Pay payments should get a category, for everyone in
/// the Space (ADR 0053).
///
/// It is asked after the payment's draft is confirmed with an expense category the merchant doesn't
/// have yet: none, or another one.
struct MerchantCategoryPrompt: Equatable, Identifiable {
    // MARK: - Public Variables

    var id: String { proposal.merchant + proposal.categoryId }
    var merchant: String { proposal.merchant }
    let categoryName: String
    /// The category the merchant gets now; `nil` when it has none, or that category was deleted.
    let currentCategoryName: String?
    let proposal: MerchantCategoryProposal
}

public protocol WalletPaymentQuestionsDeps {
    var walletCardStore: any WalletCardStoring { get }
    var learnMerchantCategoryUseCase: LearnMerchantCategoryUseCase { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var analytics: any AnalyticsService { get }
}

/// The questions asked after the draft of an Apple Pay payment was saved, and their answers.
@MainActor
final class WalletPaymentQuestions {
    typealias Deps = WalletPaymentQuestionsDeps

    // MARK: - Constructors

    init(
        deps: Deps,
        card: String?,
        merchant: String?
    ) {
        self.deps = deps
        self.card = card
        self.merchant = merchant
    }

    // MARK: - Public Methods

    /// Nil when the saved account already is the card's (its assigned one, else the default).
    func cardPrompt(
        savedAccountId: String?,
        accounts: [Account]
    ) -> CardAccountPrompt? {
        guard let card, let savedAccountId, !savedAccountId.isEmpty else { return nil }
        let current = deps.walletCardStore.assignedAccountId(forCard: card, existingAccountIds: Set(accounts.map(\.id)))
            ?? deps.userDefaultsStorage.defaultAccountId
        guard current != savedAccountId, let account = accounts.first(where: { $0.id == savedAccountId }) else { return nil }
        return CardAccountPrompt(cardName: card, accountId: account.id, accountName: account.name)
    }

    /// Returns the question about the merchant's category, if one should be asked.
    ///
    /// It is `nil` when the merchant already gets the saved expense category, or nothing was saved to
    /// learn from. A failed lookup is logged and asks nothing.
    func merchantPrompt(
        savedCategoryId: String?,
        categories: [SpendingCategory]
    ) async -> MerchantCategoryPrompt? {
        guard let merchant, let savedCategoryId,
              let category = categories.first(where: { $0.id == savedCategoryId }) else { return nil }
        let proposal: MerchantCategoryProposal
        do {
            guard let found = try await deps.learnMerchantCategoryUseCase.proposal(merchant: merchant, categoryId: savedCategoryId) else {
                return nil
            }
            proposal = found
        } catch is CancellationError {
            Logger.shared.info("[WalletPaymentQuestions] Cancelled before checking the merchant's category")
            return nil
        } catch {
            Logger.shared.error("[WalletPaymentQuestions] Can't read the merchant's category; not asking: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .merchantCategory, operation: .read)
            return nil
        }
        let current = proposal.currentCategoryId.flatMap { id in categories.first { $0.id == id }?.name }
        return MerchantCategoryPrompt(categoryName: category.name, currentCategoryName: current, proposal: proposal)
    }

    /// Always Use: the card's payments go to the prompt's account from now on.
    func useAccountForCard(_ prompt: CardAccountPrompt) {
        deps.walletCardStore.assign(accountId: prompt.accountId, toCard: prompt.cardName)
        Logger.shared.info("[WalletPaymentQuestions] A card's payments now go to account \(prompt.accountId)")
    }

    /// Always Use: the merchant's next Apple Pay payments get the prompt's category. A failure is
    /// logged and tracked; the transaction is saved either way.
    func rememberCategoryForMerchant(_ prompt: MerchantCategoryPrompt) async {
        do {
            try await deps.learnMerchantCategoryUseCase.remember(prompt.proposal)
        } catch is CancellationError {
            Logger.shared.info("[WalletPaymentQuestions] Cancelled before remembering the merchant's category")
        } catch {
            Logger.shared.error("[WalletPaymentQuestions] Can't remember the merchant's category: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .merchantCategory, operation: .write)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let card: String?
    private let merchant: String?
}
