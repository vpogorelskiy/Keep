import IntroGuideApi
import SharedAccessApi
import SwiftUI

/// Builds the app root with its ViewModel. Registered in Integration.
@MainActor
public final class AppRootViewFactory {
    public typealias Deps = AppRootViewModelDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        recovery: any DocumentRecoveryHandling,
        sharedAccessViewsFactory: any SharedAccessViewsFactory,
        introGuideViewsFactory: any IntroGuideViewsFactory
    ) {
        self.deps = deps
        self.recovery = recovery
        self.sharedAccessViewsFactory = sharedAccessViewsFactory
        self.introGuideViewsFactory = introGuideViewsFactory
    }

    // MARK: - Public Methods

    public func makeAppRootView() -> some View {
        AppRootView(
            viewModel: AppRootViewModel(deps: self.deps),
            recovery: recovery,
            recoveryScreen: sharedAccessViewsFactory.buildDocumentRecoveryScreen(),
            openingOverlay: sharedAccessViewsFactory.buildDocumentOpeningOverlay(),
            introGuide: introGuideViewsFactory.makeIntroGuideView()
        )
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let recovery: any DocumentRecoveryHandling
    private let sharedAccessViewsFactory: any SharedAccessViewsFactory
    private let introGuideViewsFactory: any IntroGuideViewsFactory
}
