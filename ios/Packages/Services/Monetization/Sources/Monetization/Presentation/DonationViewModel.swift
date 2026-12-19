import Analytics
import CoreUtilities
import Foundation
import MonetizationApi

@MainActor
protocol DonationViewModelDeps {
    var donationService: any DonationService { get }
    var analytics: any AnalyticsService { get }
}

/// State and actions of the donation sheet.
///
/// Three options, of which one is selected (Small tip at first), a quantity that multiplies it, and one Tip
/// button that buys the selection as a single purchase. Then the thank-you state. Failures stay in the sheet
/// as a message above the options.
@MainActor
final class DonationViewModel: ObservableObject {
    typealias Deps = DonationViewModelDeps

    enum Content: Equatable {
        case loading
        /// The store has no donation products, or couldn't be reached.
        case unavailable
        case options([DonationOption])
        case thankYou
    }

    enum Message: Equatable {
        case pending
        case failed
    }

    // MARK: - Public Variables

    @Published private(set) var content: Content = .loading
    @Published private(set) var isPurchasing = false
    @Published private(set) var message: Message?
    @Published private(set) var selection = Constants.defaultSelection
    @Published var quantity = Constants.defaultQuantity

    /// The selected option's store details; nil until the options load or when the store lacks it.
    var selectedOption: DonationOption? {
        guard case .options(let options) = content else { return nil }
        return options.first { $0.id == selection }
    }

    /// The Tip button's total, e.g. "€19.98", in the store's currency.
    var total: String? {
        selectedOption.map { ($0.price * Decimal(quantity)).formatted($0.priceFormatStyle) }
    }

    // MARK: - Constructors

    init(
        deps: Deps,
        source: AnalyticsDonationSource
    ) {
        self.deps = deps
        self.source = source
    }

    // MARK: - Public Methods

    /// Loads the options. Also Try Again on the unavailable state.
    func load() async {
        content = .loading
        do {
            content = .options(try await deps.donationService.loadOptions())
        } catch is CancellationError {
            Logger.shared.info("Donation: loading the options was cancelled with the sheet")
        } catch {
            Logger.shared.error("Donation: can't load the options: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: nil, operation: .read)
            content = .unavailable
        }
    }

    /// Selects an option for the Tip button; buys nothing. Ignored while a purchase runs.
    func select(_ id: DonationProductId) {
        guard !isPurchasing else { return }
        selection = id
    }

    /// Buys the selection `quantity` times in one purchase. Does nothing until the options have loaded
    /// (VoiceOver can still activate the button then) or while another purchase runs.
    func buy() async {
        guard selectedOption != nil, !isPurchasing else { return }
        let id = selection
        let count = quantity
        isPurchasing = true
        message = nil
        let result = await deps.donationService.purchase(id, quantity: count)
        isPurchasing = false
        deps.analytics.track(.donationFinished(
            tier: id.analyticsTier,
            quantity: count,
            result: result.analyticsResult,
            source: source
        ))
        switch result {
        case .purchased:
            content = .thankYou
        case .cancelled:
            break
        case .pending:
            message = .pending
        case .failed:
            Logger.shared.error("Donation: buying \(count) × \(id.rawValue) failed")
            message = .failed
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let source: AnalyticsDonationSource

    // MARK: - Constants

    private enum Constants {
        static let defaultSelection = DonationProductId.one
        static let defaultQuantity = 1
    }
}

// MARK: - Private Methods

private extension DonationProductId {
    var analyticsTier: AnalyticsDonationTier {
        switch self {
        case .one: .one
        case .ten: .ten
        case .twentyFive: .twentyFive
        }
    }
}

private extension DonationResult {
    var analyticsResult: AnalyticsDonationResult {
        switch self {
        case .purchased: .purchased
        case .cancelled: .cancelled
        case .pending: .pending
        case .failed: .failed
        }
    }
}
