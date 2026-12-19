import CoreUtilities
import MonetizationApi

/// The real donation service, on the App Store (through `DonationStore`). Donations unlock nothing; a
/// verified one only sets the device-local `hasDonated` flag that hides the support card.
@MainActor
public final class StoreKitDonationService: DonationService {
    // MARK: - Public Variables

    public let isAvailable: Bool
    public var hasDonated: Bool { userDefaults.hasDonated }

    // MARK: - Constructors

    public convenience init(userDefaults: UserDefaultsStorageProtocol) {
        self.init(
            store: StoreKitDonationStore(),
            userDefaults: userDefaults,
            isAvailable: DonationAvailability.isEnabledLogging(in: .main)
        )
    }

    init(
        store: any DonationStore,
        userDefaults: UserDefaultsStorageProtocol,
        isAvailable: Bool
    ) {
        self.store = store
        self.userDefaults = userDefaults
        self.isAvailable = isAvailable
    }

    // MARK: - Public Methods

    public func start() {
        guard transactionsTask == nil else { return }
        let transactions = store.donationTransactions()
        transactionsTask = Task { [weak self] in
            for await isVerified in transactions where isVerified {
                self?.recordDonation()
            }
        }
    }

    public func loadOptions() async throws -> [DonationOption] {
        let options = try await store.loadOptions(for: DonationProductId.allCases)
        guard !options.isEmpty else { throw DonationError.noProducts }
        return options
    }

    public func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async -> DonationResult {
        let quantity = DonationQuantity.clamped(quantity)
        do {
            switch try await store.purchase(id, quantity: quantity) {
            case .verified:
                recordDonation()
                return .purchased
            case .cancelled:
                return .cancelled
            case .pending:
                return .pending
            case .failed:
                return .failed
            }
        } catch {
            Logger.shared.error("StoreKitDonationService: buying \(quantity) × \(id.rawValue) failed: \(error)")
            return .failed
        }
    }

    // MARK: - Private Variables

    private let store: any DonationStore
    private var userDefaults: UserDefaultsStorageProtocol
    private var transactionsTask: Task<Void, Never>?
}

// MARK: - Private Methods

private extension StoreKitDonationService {
    func recordDonation() {
        userDefaults.hasDonated = true
    }
}
