import IntroGuideApi
import SwiftUI

/// Builds the intro around the app's one `IntroGuideCoordinator`. Registered in `Container+IntroGuide`.
@MainActor
final class IntroGuideViewsFactoryImpl: IntroGuideViewsFactory {
    // MARK: - Constructors

    init(coordinator: IntroGuideCoordinator) {
        self.coordinator = coordinator
    }

    // MARK: - Public Methods

    func makeIntroGuideView() -> AnyView {
        let coordinator = coordinator
        return AnyView(IntroGuideScreen(viewModel: IntroGuideViewModel(coordinator: coordinator)))
    }

    // MARK: - Private Variables

    private let coordinator: IntroGuideCoordinator
}
