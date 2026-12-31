import Analytics
import FactoryKit
import IntroGuideApi

extension Container {
    /// Whether the first-launch intro is still pending, for the app's root view.
    public var introGuideStatus: Factory<any IntroGuideStatusProviding> {
        self { MainActor.assumeIsolated { self.introGuideCoordinator() } }
    }

    public var introGuideViewsFactory: Factory<any IntroGuideViewsFactory> {
        self { MainActor.assumeIsolated { IntroGuideViewsFactoryImpl(coordinator: self.introGuideCoordinator()) } }
            .singleton
    }

    /// One per app: the intro's screen and the root view must agree on what's pending.
    var introGuideCoordinator: Factory<IntroGuideCoordinator> {
        self { MainActor.assumeIsolated { IntroGuideCoordinator(analyticsConsent: self.analyticsConsentController()) } }
            .singleton
    }
}
