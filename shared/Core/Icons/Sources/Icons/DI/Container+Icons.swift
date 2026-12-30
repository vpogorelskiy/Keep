import CoreUtilities
import FactoryKit

public extension Container {
    var getRecentIconsUseCase: Factory<GetRecentIconsUseCase> {
        self { GetRecentIconsUseCaseImpl(userDefaultsStorage: self.userDefaultsStorage()) }
            .shared
    }

    var recordIconUsageUseCase: Factory<RecordIconUsageUseCase> {
        self { RecordIconUsageUseCaseImpl(userDefaultsStorage: self.userDefaultsStorage()) }
            .shared
    }
}
