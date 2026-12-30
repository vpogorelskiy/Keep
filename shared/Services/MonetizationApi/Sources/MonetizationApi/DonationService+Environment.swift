import MonetizationApi
import SwiftUI

private struct DonationServiceKey: EnvironmentKey {
    static let defaultValue: any DonationService = UnavailableDonationService()
}

public extension EnvironmentValues {
    /// The service the donation sheet buys through. `AppRootView` supplies the registered one;
    /// without it (previews, tests) tips are simply unavailable.
    var donationService: any DonationService {
        get { self[DonationServiceKey.self] }
        set { self[DonationServiceKey.self] = newValue }
    }
}

/// The stand-in when no service was supplied: nothing is for sale, nothing shows.
@MainActor
private final class UnavailableDonationService: DonationService {
    nonisolated init() {}

    var isAvailable: Bool { false }
    var hasDonated: Bool { false }

    func start() {}
    func loadOptions() async throws -> [DonationOption] { throw DonationError.noProducts }
    func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async -> DonationResult { .failed }
}
