import CoreUI
import Foundation

/// Navigation the Apple Pay screens ask for; AppUI resolves them on the Settings sheet's stack.
public enum WalletPaymentsActions: ViewAction {
    /// Apple Pay › Merchants.
    case openMerchants
    /// Pick another category for the merchant `merchantId` (a `MerchantCategory` id); `categoryId` is
    /// its current one, `nil` when that category was deleted.
    case changeMerchantCategory(
        merchantId: String,
        categoryId: String?
    )

    // MARK: - Public Variables

    public var id: String {
        switch self {
        case .openMerchants: "openMerchants"
        case .changeMerchantCategory(let merchantId, _): "changeMerchantCategory-\(merchantId)"
        }
    }
}
