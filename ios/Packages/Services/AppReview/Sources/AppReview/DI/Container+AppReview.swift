import CoreUtilities
import FactoryKit

public extension Container {
    var appReviewService: Factory<AppReviewService> {
        self {
            MainActor.assumeIsolated {
                AppReviewService(userDefaultsStorage: self.userDefaultsStorage())
            }
        }
        .singleton
    }
}
