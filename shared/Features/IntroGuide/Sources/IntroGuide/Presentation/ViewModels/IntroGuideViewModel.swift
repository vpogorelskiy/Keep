#if canImport(SkipFuse)
import SkipFuse
#endif
import Foundation
import Observation

/// State of `IntroGuideScreen`: the step on screen (the first pending one) and its answers.
@MainActor
@Observable
final class IntroGuideViewModel {
    // MARK: - Public Variables

    /// The step to show; `nil` once every step is answered (the intro is then removed by the app's root view).
    var currentStep: IntroGuideStep? {
        coordinator.pendingSteps.first
    }

    // MARK: - Constructors

    init(coordinator: IntroGuideCoordinator) {
        self.coordinator = coordinator
    }

    // MARK: - Public Methods

    /// Share (`true`) or Not now (`false`) on the usage statistics step.
    func chooseAnalyticsConsent(shared: Bool) {
        coordinator.answerAnalyticsConsent(shared: shared)
    }

    // MARK: - Private Variables

    private let coordinator: IntroGuideCoordinator
}
