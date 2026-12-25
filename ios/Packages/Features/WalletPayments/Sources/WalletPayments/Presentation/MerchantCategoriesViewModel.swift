import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import Observation
import WalletPaymentsApi

/// A merchant on Settings › Apple Pay › Merchants.
public struct MerchantCategoryRow: Equatable, Identifiable, Sendable {
    // MARK: - Public Variables

    /// The `MerchantCategory` id.
    public let id: String
    /// As Wallet sent it in the last confirmation.
    public let merchant: String
    /// The category its payments get.
    ///
    /// All `nil` when that category was deleted: the row shows "No category", and the mapping works again if the
    /// category comes back.
    public let categoryId: String?
    public let categoryName: String?
    public let categoryIconId: String?
}

@MainActor
public protocol MerchantCategoriesViewModelDeps {
    var merchantCategoryRepository: MerchantCategoryRepository { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// Settings › Apple Pay › Merchants: the Space's learned merchant → category mappings,
/// sorted by merchant. A row's category is changed through the category picker (`setCategory`, the
/// router's context) and a row is removed by swipe. A failed change or delete is logged, tracked and
/// shown as a toast; the list keeps showing what the store has.
@MainActor
@Observable
public final class MerchantCategoriesViewModel {
    public typealias Deps = MerchantCategoriesViewModelDeps

    // MARK: - Public Variables

    public private(set) var rows: [MerchantCategoryRow] = []
    public private(set) var hasLoaded = false
    /// The failure toast to show; the toast clears it.
    public var toast: Toast?

    public var isEmpty: Bool { hasLoaded && rows.isEmpty }

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Observes the mappings and the categories until the calling task is cancelled. The screen
    /// calls it from `.task`.
    public func start() async {
        async let merchantsFollowed: Void = followMerchantMappings()
        async let categoriesFollowed: Void = followCategories()
        _ = await (merchantsFollowed, categoriesFollowed)
    }

    /// Gives the merchant `merchantId` the category `categoryId`. Nothing is written when it already
    /// has it.
    public func changeCategory(
        _ categoryId: String,
        forMerchantId merchantId: String
    ) async {
        guard let row = rows.first(where: { $0.id == merchantId }) else {
            Logger.shared.info("\(Constants.logTag) Merchant \(merchantId) is gone; category not changed")
            return
        }
        guard row.categoryId != categoryId else { return }
        do {
            try await deps.merchantCategoryRepository.saveMerchantCategory(
                MerchantCategory(id: row.id, merchant: row.merchant, categoryId: categoryId)
            )
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Change of merchant \(merchantId) cancelled")
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't change the category of merchant \(merchantId): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .merchantCategory, operation: .write)
            showFailure(Strings.WalletPayments.merchantChangeFailed)
        }
    }

    /// The trailing swipe: removes the merchant. Its next confirmed payment asks again.
    public func delete(_ row: MerchantCategoryRow) async {
        do {
            try await deps.merchantCategoryRepository.deleteMerchantCategory(id: row.id)
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Removal of merchant \(row.id) cancelled")
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't remove merchant \(row.id): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .merchantCategory, operation: .delete)
            showFailure(Strings.WalletPayments.merchantDeleteFailed)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// The latest values of the two sources, applied together once both have arrived.
    private var latestMappings: [MerchantCategory]?
    private var latestCategories: [SpendingCategory]?

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[MerchantCategories]"
    }
}

// MARK: - MerchantCategoriesContext

extension MerchantCategoriesViewModel: MerchantCategoriesContext {
    public func setCategory(
        _ categoryId: String,
        forMerchantId merchantId: String
    ) {
        Task { await changeCategory(categoryId, forMerchantId: merchantId) }
    }
}

// MARK: - Private Methods

private extension MerchantCategoriesViewModel {
    func followMerchantMappings() async {
        for await mappings in deps.merchantCategoryRepository.merchantCategoriesUpdates() {
            latestMappings = mappings
            applyIfReady()
        }
    }

    func followCategories() async {
        for await categories in deps.observeCategoriesUseCase.execute() {
            latestCategories = categories
            applyIfReady()
        }
    }

    /// Waits for both sources before the first rows, like the CombineLatest it replaces.
    func applyIfReady() {
        guard let latestMappings, let latestCategories else { return }
        apply(mappings: latestMappings, categories: latestCategories)
    }

    func apply(
        mappings: [MerchantCategory],
        categories: [SpendingCategory]
    ) {
        let byId = Dictionary(categories.map { ($0.id, $0) }) { first, _ in first }
        rows = mappings.map { mapping in
            let category = byId[mapping.categoryId]
            return MerchantCategoryRow(
                id: mapping.id,
                merchant: mapping.merchant,
                categoryId: category?.id,
                categoryName: category?.name,
                categoryIconId: category.map { $0.icon ?? Icons.Categories.default }
            )
        }
        hasLoaded = true
    }

    func showFailure(_ message: String) {
        toast = Toast(message: message, icon: Icons.WalletPayments.failed)
    }
}
