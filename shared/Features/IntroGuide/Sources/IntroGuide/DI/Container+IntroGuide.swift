import Analytics
import FactoryKit
import IntroGuideApi

extension Container {
    /// Whether the first-launch intro is still pending, for `AppRootView`.
    public var introGuideStatus: Factory<any IntroGuideStatusProviding> {
        self { MainActor.assumeIsolated { self.introGuideCoordinator() } }
    }

    public var introGuideViewsFactory: Factory<any IntroGuideViewsFactory> {
        self { MainActor.assumeIsolated { IntroGuideViewsFactoryImpl(coordinator: self.introGuideCoordinator()) } }
            .singleton
    }

    /// One per app: the intro's screen and `AppRootView` must agree on what's pending.
    var introGuideCoordinator: Factory<IntroGuideCoordinator> {
        self { MainActor.assumeIsolated { IntroGuideCoordinator(analyticsConsent: self.analyticsConsentController()) } }
            .singleton
    }
}
