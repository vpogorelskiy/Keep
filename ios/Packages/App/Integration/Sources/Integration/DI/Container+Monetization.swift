import Analytics
import AppReview
import CoreUtilities
import FactoryKit
import Monetization
import MonetizationApi

/// The support card reads the review prompt's session flag (AppReview) next to the donation service
/// (Monetization); only Integration sees both.
@MainActor
private struct ContainerSupportCardViewModelDeps: SupportCardViewModelDeps {
    var userDefaults: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var donationService: any DonationService { Container.shared.donationService() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var hasRequestedReviewThisSession: Bool { Container.shared.appReviewService().hasRequestedReviewThisSession }
}

extension Container {
    /// One per launch: a card that showed stays for the session. Registered here because it needs
    /// AppReview's session flag next to Monetization's donation service.
    var supportCardViewModel: Factory<SupportCardViewModel> {
        self { MainActor.assumeIsolated { SupportCardViewModel(deps: ContainerSupportCardViewModelDeps()) } }
            .singleton
    }
}
