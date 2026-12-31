import Analytics
import CoreUtilities
import FactoryKit
import MonetizationApi

public extension Container {
    /// The app-wide donation service (ADR 0045).
    ///
    /// - Debug builds (`USE_MOCK_IAP`): ``MockDonationService``, with the `Products.storekit` options. UI
    ///   tests set its outcome with `-dev.mock.donationOutcome`.
    /// - Beta and Release builds: ``StoreKitDonationService``, asking for the products under the build's
    ///   `KeepTipProductPrefix` (ADR 0060). Beta's are in the sandbox.
    ///
    /// Both report the build's `KeepTipsEnabled` as `isAvailable`, off in Release 1.0. The mock is also off
    /// with `-dev.mock.donationOutcome off`.
    var donationService: Factory<any DonationService> {
        self {
            MainActor.assumeIsolated {
                #if USE_MOCK_IAP
                MockDonationService(userDefaults: self.userDefaultsStorage()) as any DonationService
                #else
                StoreKitDonationService(userDefaults: self.userDefaultsStorage()) as any DonationService
                #endif
            }
        }
        .singleton
    }

    var donationViewsFactory: Factory<any DonationViewsFactory> {
        self { MainActor.assumeIsolated { DonationViewsFactoryImpl(deps: ContainerDonationViewModelDeps()) } }.shared
    }
}

private struct ContainerDonationViewModelDeps: DonationViewModelDeps {
    var donationService: any DonationService { Container.shared.donationService() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}
