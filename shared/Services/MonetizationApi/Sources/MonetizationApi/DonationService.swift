/// How a donation purchase ended.
public enum DonationResult: Equatable, Sendable {
    case purchased
    case cancelled
    /// Waiting for someone else, e.g. Ask to Buy or a payment problem to resolve. It goes through
    /// later on its own, without the donation sheet.
    case pending
    case failed
}

/// Why the donation options can't be shown.
public enum DonationError: Error, Equatable {
    /// The store answered with none of the donation products.
    case noProducts
}

/// Donations through the App Store, or a mock in Debug builds and UI tests (ADR 0045). The UI
/// calls them tips; see the ADR for why the code says donation.
@MainActor
public protocol DonationService: AnyObject {
    /// False when this build has tips switched off (`DonationAvailability`): Support Keep and the support card are
    /// then hidden. Fixed for the launch.
    var isAvailable: Bool { get }
    /// True once a donation went through on this device. It unlocks nothing; it only hides the one-time
    /// support card.
    var hasDonated: Bool { get }

    /// Finishes the donations StoreKit still holds (an approved Ask to Buy, a purchase the app didn't see
    /// end) and keeps doing so as they arrive. Call once at launch; later calls do nothing.
    func start()
    /// The donation options in the sheet's order. Throws `DonationError.noProducts` when the store has none.
    func loadOptions() async throws -> [DonationOption]
    /// Buys `quantity` of one option as a single purchase. StoreKit allows 1...10.
    func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async -> DonationResult
}
