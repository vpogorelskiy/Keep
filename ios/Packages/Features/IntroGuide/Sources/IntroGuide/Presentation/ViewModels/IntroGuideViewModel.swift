import Combine
import Foundation

/// State of `IntroGuideScreen`: the step on screen (the first pending one) and its answers.
@MainActor
final class IntroGuideViewModel: ObservableObject {
    // MARK: - Public Variables

    /// The step to show; `nil` once every step is answered (the intro is then removed by `AppRootView`).
    @Published private(set) var currentStep: IntroGuideStep?

    // MARK: - Constructors

    init(coordinator: IntroGuideCoordinator) {
        self.coordinator = coordinator
        currentStep = coordinator.pendingSteps.first
        stepsCancellable = coordinator.$pendingSteps
            .map(\.first)
            .removeDuplicates()
            .sink { [weak self] step in self?.currentStep = step }
    }

    // MARK: - Public Methods

    /// Share (`true`) or Not now (`false`) on the usage statistics step.
    func chooseAnalyticsConsent(shared: Bool) {
        coordinator.answerAnalyticsConsent(shared: shared)
    }

    // MARK: - Private Variables

    private let coordinator: IntroGuideCoordinator
    private var stepsCancellable: AnyCancellable?
}
