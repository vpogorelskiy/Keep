import AboutApi
import Analytics
import Factory

public extension Container {
    var aboutViewsFactory: Factory<AboutViewsFactory> {
        self { MainActor.assumeIsolated { AboutViewsFactoryImpl(usageStatistics: self.analyticsConsentController()) } }
            .shared
    }
}
