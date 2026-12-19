import CoreUtilities
import MonetizationApi
import StoreKit

/// What `StoreKitDonationService` needs from the App Store.
@MainActor
protocol DonationStore: AnyObject {
    func loadOptions(for ids: [DonationProductId]) async throws -> [DonationOption]
    /// Throws `DonationStoreError.unknownProduct` for a product `loadOptions` didn't return.
    func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async throws -> DonationStorePurchase
    /// Every donation transaction StoreKit delivers outside a purchase call, finished before it's reported:
    /// `true` for a verified one. Unfinished transactions arrive first, right after launch.
    func donationTransactions() -> AsyncStream<Bool>
}

/// How a store purchase ended.
enum DonationStorePurchase: Equatable {
    case verified
    case cancelled
    case pending
    /// Failed verification or ended in a way StoreKit doesn't document.
    case failed
}

enum DonationStoreError: Error, Equatable {
    case unknownProduct
}

@MainActor
final class StoreKitDonationStore: DonationStore {
    // MARK: - Constructors

    init(productPrefix: String? = DonationProductId.productPrefix(in: .main)) {
        self.productPrefix = productPrefix
    }

    // MARK: - Public Methods

    func loadOptions(for ids: [DonationProductId]) async throws -> [DonationOption] {
        guard let productPrefix else {
            Logger.shared.error("StoreKitDonationStore: no tip product prefix in Info.plist, so there are no products")
            return []
        }
        let loaded = try await Product.products(for: ids.map { $0.productId(prefix: productPrefix) })
        // The store shouldn't return a product twice; if it does, keep the first instead of crashing.
        let pairs = loaded.compactMap { product in
            DonationProductId(productId: product.id, prefix: productPrefix).map { ($0, product) }
        }
        products = Dictionary(pairs) { first, _ in first }
        return ids.compactMap { id in products[id].map { Self.option(id: id, product: $0) } }
    }

    func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async throws -> DonationStorePurchase {
        guard let product = products[id] else { throw DonationStoreError.unknownProduct }
        switch try await product.purchase(options: [.quantity(quantity)]) {
        case let .success(.verified(transaction)):
            await transaction.finish()
            return .verified
        case let .success(.unverified(transaction, error)):
            // Left unfinished: StoreKit delivers it again, and `donationTransactions()` logs it then.
            Logger.shared.error("StoreKitDonationStore: donation \(transaction.productID) failed verification: \(error)")
            return .failed
        case .userCancelled:
            return .cancelled
        case .pending:
            return .pending
        @unknown default:
            Logger.shared.error("StoreKitDonationStore: unknown purchase result for \(id.rawValue)")
            return .failed
        }
    }

    /// `Transaction.updates` delivers unfinished transactions once at launch, then approvals and
    /// purchases made elsewhere. Donations are finished so StoreKit doesn't deliver them again; other
    /// products (old Beta sandbox purchases) are left alone.
    func donationTransactions() -> AsyncStream<Bool> {
        // Without a prefix nothing matches, so transactions stay unfinished and come again.
        if productPrefix == nil {
            Logger.shared.error("StoreKitDonationStore: no tip product prefix in Info.plist, so pending tips aren't finished")
        }
        let donationIds = Set(productPrefix.map { prefix in
            DonationProductId.allCases.map { $0.productId(prefix: prefix) }
        } ?? [])
        return AsyncStream { continuation in
            let task = Task {
                for await update in Transaction.updates {
                    switch update {
                    case let .verified(transaction) where donationIds.contains(transaction.productID):
                        await transaction.finish()
                        continuation.yield(true)
                    case let .unverified(transaction, error) where donationIds.contains(transaction.productID):
                        Logger.shared.error("StoreKitDonationStore: unverified donation \(transaction.productID): \(error)")
                        continuation.yield(false)
                    default:
                        continue
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - Private Variables

    private var products: [DonationProductId: Product] = [:]
    private let productPrefix: String?
}

// MARK: - Private Methods

private extension StoreKitDonationStore {
    static func option(
        id: DonationProductId,
        product: Product
    ) -> DonationOption {
        DonationOption(
            id: id,
            displayPrice: product.displayPrice,
            price: product.price,
            priceFormatStyle: product.priceFormatStyle
        )
    }
}
