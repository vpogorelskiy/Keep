import Analytics
import Combine
import IntroGuideApi

/// Which intro steps are still pending, derived from where each step keeps its answer, and how to answer
/// them. One per app (`Container+IntroGuide`), shared by `AppRootView` (whether to show the intro) and the
/// intro's own screen.
@MainActor
final class IntroGuideCoordinator: ObservableObject {
    // MARK: - Public Variables

    /// Steps still to show, in `IntroGuideStep` order.
    @Published private(set) var pendingSteps: [IntroGuideStep]

    // MARK: - Constructors

    init(analyticsConsent: AnalyticsConsentController) {
        self.analyticsConsent = analyticsConsent
        pendingSteps = Self.pendingSteps(consent: analyticsConsent.consent)
        // `$consent` emits before the property changes; the emitted value is the new one.
        consentCancellable = analyticsConsent.$consent
            .map(Self.pendingSteps(consent:))
            .removeDuplicates()
            .sink { [weak self] steps in self?.pendingSteps = steps }
    }

    // MARK: - Public Methods

    /// Share (`true`) or Not now (`false`): stored and applied right away, which answers the step.
    func answerAnalyticsConsent(shared: Bool) {
        analyticsConsent.choose(shared: shared)
    }

    // MARK: - Private Variables

    private let analyticsConsent: AnalyticsConsentController
    private var consentCancellable: AnyCancellable?
}

// MARK: - IntroGuideStatusProviding

extension IntroGuideCoordinator: IntroGuideStatusProviding {
    var isPending: Bool {
        !pendingSteps.isEmpty
    }

    var isPendingPublisher: AnyPublisher<Bool, Never> {
        $pendingSteps
            .map { !$0.isEmpty }
            .removeDuplicates()
            .eraseToAnyPublisher()
    }
}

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
