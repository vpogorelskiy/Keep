import Analytics
import SwiftUI

public extension EnvironmentValues {
    /// The service that says whether the build offers tips.
    ///
    /// The iOS app's root supplies the registered one. Without it (previews, tests, the Android app) tips are
    /// unavailable.
    var donationService: any DonationService {
        get { self[DonationServiceKey.self] }
        set { self[DonationServiceKey.self] = newValue }
    }

    /// The factory of the screen `.donationSheet` presents; supplied together with ``donationService``.
    var donationViewsFactory: any DonationViewsFactory {
        get { self[DonationViewsFactoryKey.self] }
        set { self[DonationViewsFactoryKey.self] = newValue }
    }
}

// MARK: - Environment Keys

private struct DonationServiceKey: EnvironmentKey {
    static let defaultValue: any DonationService = UnavailableDonationService()
}

private struct DonationViewsFactoryKey: EnvironmentKey {
    static let defaultValue: any DonationViewsFactory = UnavailableDonationViewsFactory()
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

/// Never asked: ``SupportKeepEntry`` hides every way to the sheet while tips are unavailable.
private struct UnavailableDonationViewsFactory: DonationViewsFactory {
    // The synthesized one is isolated to the main actor, and an environment key's default value isn't.
    // swiftlint:disable:next unneeded_synthesized_initializer
    nonisolated init() {}

    func buildDonationView(source: AnalyticsDonationSource) -> AnyView {
        AnyView(EmptyView())
    }
}
