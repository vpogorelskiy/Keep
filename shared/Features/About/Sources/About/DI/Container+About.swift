import AboutApi
import Analytics
import FactoryKit

public extension Container {
    var aboutViewsFactory: Factory<AboutViewsFactory> {
        self { MainActor.assumeIsolated { AboutViewsFactoryImpl(usageStatistics: self.analyticsConsentController()) } }
            .shared
    }
}
