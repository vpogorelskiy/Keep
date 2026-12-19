#if USE_MOCK_IAP
import CoreUtilities
import Foundation
import MonetizationApi

/// What the mock donation service does, set with the launch argument `-dev.mock.donationOutcome <raw value>`.
///
/// UI tests and screenshots use it. Without it every purchase goes through.
enum MockDonationOutcome: String {
    case purchased
    case cancelled
    case pending
    case failed
    case unavailable
    case loading
    case purchasing
    /// The build has tips switched off, as Release 1.0 (`KEEP_TIPS_ENABLED = NO`): no Support Keep rows, no
    /// support card.
    case off
}

/// The donation service of Debug builds and UI tests: the `Products.storekit` options, no StoreKit.
///
/// It is compiled out of Beta and Release builds (`USE_MOCK_IAP`, ADR 0045).
@MainActor
final class MockDonationService: DonationService {
    // MARK: - Public Variables

    /// The build's `KeepTipsEnabled` (YES in Debug), unless the launch outcome is `off`.
    let isAvailable: Bool
    var hasDonated: Bool { userDefaults.hasDonated }

    // MARK: - Constructors

    /// The outcome comes from the `-dev.mock.donationOutcome` launch argument.
    convenience init(userDefaults: UserDefaultsStorageProtocol) {
        self.init(
            userDefaults: userDefaults,
            outcome: Self.launchOutcome,
            delay: Constants.delay,
            isEnabledInBuild: DonationAvailability.isEnabledLogging(in: .main)
        )
    }

    init(
        userDefaults: UserDefaultsStorageProtocol,
        outcome: @escaping () -> MockDonationOutcome?,
        delay: Duration,
        isEnabledInBuild: Bool
    ) {
        self.userDefaults = userDefaults
        self.outcome = outcome
        self.delay = delay
        self.isAvailable = isEnabledInBuild && outcome() != .off
    }

    // MARK: - Public Methods

    func start() {}

    func loadOptions() async throws -> [DonationOption] {
        switch outcome() {
        case .unavailable:
            throw DonationError.noProducts
        case .loading:
            try await Self.waitForever()
        default:
            try await Task.sleep(for: delay)
        }
        return Self.options
    }

    func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async -> DonationResult {
        let outcome = outcome() ?? .purchased
        do {
            if outcome == .purchasing {
                try await Self.waitForever()
            }
            try await Task.sleep(for: delay)
        } catch {
            Logger.shared.info("MockDonationService: the purchase of \(id.rawValue) was cancelled with its task")
            return .cancelled
        }
        switch outcome {
        case .cancelled: return .cancelled
        case .pending: return .pending
        case .failed: return .failed
        case .purchased, .unavailable, .loading, .purchasing, .off:
            userDefaults.hasDonated = true
            return .purchased
        }
    }

    // MARK: - Private Variables

    private var userDefaults: UserDefaultsStorageProtocol
    private let outcome: () -> MockDonationOutcome?
    private let delay: Duration

    // MARK: - Constants

    private enum Constants {
        static let delay: Duration = .milliseconds(300)
        static let outcomeKey = "dev.mock.donationOutcome"
        static let currencyCode = "EUR"
    }
}

// MARK: - Private Methods

private extension MockDonationService {
    static let options: [DonationOption] = [
        option(.one, price: 0.99),
        option(.ten, price: 9.99),
        option(.twentyFive, price: 24.99)
    ]

    static func launchOutcome() -> MockDonationOutcome? {
        UserDefaults.standard.string(forKey: Constants.outcomeKey).flatMap(MockDonationOutcome.init(rawValue:))
    }

    static func option(
        _ id: DonationProductId,
        price: Decimal
    ) -> DonationOption {
        let style = Decimal.FormatStyle.Currency(code: Constants.currencyCode)
        return DonationOption(id: id, displayPrice: price.formatted(style), price: price, priceFormatStyle: style)
    }

    static func waitForever() async throws {
        while true {
            try await Task.sleep(for: .seconds(60))
        }
    }
}
#endif
