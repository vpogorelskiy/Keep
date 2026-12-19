import IntroGuideApi
import SwiftUI

/// Builds the app root with its ViewModel. Registered in Integration.
@MainActor
public final class AppRootViewFactory {
    public typealias Deps = AppRootViewModelDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        recoveryDeps: DocumentRecoveryViewModelDeps,
        introGuideViewsFactory: any IntroGuideViewsFactory
    ) {
        self.deps = deps
        self.recoveryDeps = recoveryDeps
        self.introGuideViewsFactory = introGuideViewsFactory
    }

    // MARK: - Public Methods

    public func makeAppRootView() -> some View {
        AppRootView(
            viewModel: AppRootViewModel(deps: self.deps),
            recoveryViewModel: DocumentRecoveryViewModel(deps: self.recoveryDeps),
            introGuide: introGuideViewsFactory.makeIntroGuideView()
        )
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let recoveryDeps: DocumentRecoveryViewModelDeps
    private let introGuideViewsFactory: any IntroGuideViewsFactory
}
