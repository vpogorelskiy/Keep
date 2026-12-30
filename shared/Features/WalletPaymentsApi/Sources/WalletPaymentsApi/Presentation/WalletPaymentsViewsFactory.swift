import SwiftUI

/// Screens of the Apple Pay payments feature.
public protocol WalletPaymentsViewsFactory {
    /// Settings › Apple Pay: setup checklist and cards (iOS 27+). Pushed onto the Settings sheet's
    /// stack; it has no `NavigationStack` of its own.
    func buildApplePaySetupView() -> AnyView

    /// Settings › Apple Pay › Merchants: the learned merchant → category mappings. Its
    /// `changeMerchantCategory` action asks the router for a category picker; the picked id goes
    /// back through the result's context.
    func buildMerchantCategoriesView() -> MerchantCategoriesViewResult
}

/// What the router hands back to the Merchants screen.
@MainActor
public protocol MerchantCategoriesContext: AnyObject {
    /// The category picked for the merchant `merchantId` (a `MerchantCategory` id).
    func setCategory(
        _ categoryId: String,
        forMerchantId merchantId: String
    )
}

/// The Merchants view and the context its router uses.
public struct MerchantCategoriesViewResult {
    // MARK: - Public Variables

    public let view: AnyView
    public let context: MerchantCategoriesContext

    // MARK: - Constructors

    public init(
        view: AnyView,
        context: MerchantCategoriesContext
    ) {
        self.view = view
        self.context = context
    }
}
