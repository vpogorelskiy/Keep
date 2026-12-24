import Analytics
import CoreUI
import FactoryKit
import HelpApi

public extension Container {
    /// One per app: TipKit is configured once, and every feature reports to the same tips.
    var featureTipsController: Factory<FeatureTipsController> {
        self {
            MainActor.assumeIsolated {
                FeatureTipsController(
                    deps: FeatureTipsControllerDepsImpl(
                        tipKitClient: SystemTipKitClient(),
                        analytics: self.analyticsService(),
                        tipPreviews: self.featureTipPreviews()
                    ),
                    launchOptions: FeatureTipsLaunchOptions(
                        isUITesting: UITestLaunchConfigurator.isUITesting,
                        resetsStorage: UITestLaunchConfigurator.resetsStorage,
                        showTipsValue: UITestLaunchConfigurator.showTipsValue
                    )
                )
            }
        }
        .singleton
    }

    /// One per app: the anchors and `featureTipsController` share the previews.
    internal var featureTipPreviews: Factory<FeatureTipPreviews> {
        self { MainActor.assumeIsolated { FeatureTipPreviews() } }
            .singleton
    }

    /// The TipKit popovers behind `featureTip(_:arrowEdge:)`; the app's root puts them into the environment.
    var featureTipAnchoring: Factory<any FeatureTipAnchoring> {
        self { MainActor.assumeIsolated { TipKitFeatureTipAnchoring(previews: self.featureTipPreviews()) } }
            .singleton
    }

    /// `featureTipsController` as the protocol Settings › Developer gets through its Deps.
    var featureTipPreviewing: Factory<any FeatureTipPreviewing> {
        self { MainActor.assumeIsolated { self.featureTipsController() } }
    }

    /// `featureTipsController` as the protocol features get through their Deps.
    var featureTipEvents: Factory<any FeatureTipEventReporting> {
        self { MainActor.assumeIsolated { self.featureTipsController() } }
    }
}

/// The services `FeatureTipsController` uses.
private struct FeatureTipsControllerDepsImpl: FeatureTipsControllerDeps {
    let tipKitClient: any TipKitClient
    let analytics: any AnalyticsService
    let tipPreviews: FeatureTipPreviews
}
