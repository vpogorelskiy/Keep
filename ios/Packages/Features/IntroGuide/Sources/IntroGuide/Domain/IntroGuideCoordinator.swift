import Analytics
import Foundation
import IntroGuideApi
import Observation

/// Which intro steps are still pending, derived from where each step keeps its answer, and how to answer
/// them. One per app (`Container+IntroGuide`), shared by `AppRootView` (whether to show the intro) and the
/// intro's own screen.
@MainActor
@Observable
final class IntroGuideCoordinator {
    // MARK: - Public Variables

    /// Steps still to show, in `IntroGuideStep` order.
    private(set) var pendingSteps: [IntroGuideStep]

    // MARK: - Constructors

    init(analyticsConsent: AnalyticsConsentController) {
        self.analyticsConsent = analyticsConsent
        pendingSteps = Self.pendingSteps(consent: analyticsConsent.consent)
        // Synchronous, so the answered step leaves with the answer.
        analyticsConsent.onConsentChange = { [weak self] consent in
            self?.pendingSteps = Self.pendingSteps(consent: consent)
        }
    }

    // MARK: - Public Methods

    /// Share (`true`) or Not now (`false`): stored and applied right away, which answers the step.
    func answerAnalyticsConsent(shared: Bool) {
        analyticsConsent.choose(shared: shared)
    }

    // MARK: - IntroGuideStatusProviding

    var isPending: Bool {
        !pendingSteps.isEmpty
    }

    // MARK: - Private Variables

    private let analyticsConsent: AnalyticsConsentController
}

// MARK: - IntroGuideStatusProviding

extension IntroGuideCoordinator: IntroGuideStatusProviding {}

// MARK: - Private Methods

private extension IntroGuideCoordinator {
    static func pendingSteps(consent: AnalyticsConsent) -> [IntroGuideStep] {
        IntroGuideStep.allCases.filter { step in
            switch step {
            case .analyticsConsent: consent == .notAsked
            }
        }
    }
}
