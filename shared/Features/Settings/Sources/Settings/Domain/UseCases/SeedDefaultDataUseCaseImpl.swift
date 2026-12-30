import SettingsApi
import StorageApi

public final class SeedDefaultDataUseCaseImpl: SeedDefaultDataUseCase {

    // MARK: - Constructors

    public init(seeder: DefaultDataSeeding) {
        self.seeder = seeder
    }

    // MARK: - Public Methods

    public func execute() async throws {
        try await seeder.seedDefaultData()
    }

    // MARK: - Private Variables

    private let seeder: DefaultDataSeeding
}
