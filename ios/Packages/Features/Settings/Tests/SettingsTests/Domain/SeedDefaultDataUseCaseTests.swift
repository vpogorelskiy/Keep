@testable import Settings
import StorageApi
import XCTest

final class SeedDefaultDataUseCaseTests: XCTestCase {
    func testExecuteSeedsThroughTheSeeder() async throws {
        let seeder = DefaultDataSeederSpy()
        let sut = SeedDefaultDataUseCaseImpl(seeder: seeder)

        try await sut.execute()

        XCTAssertEqual(seeder.callCount, 1)
    }

    func testExecutePassesTheSeedersErrorOn() async {
        let seeder = DefaultDataSeederSpy(error: SeedError.failed)
        let sut = SeedDefaultDataUseCaseImpl(seeder: seeder)

        do {
            try await sut.execute()
            XCTFail("Expected the seeder's error")
        } catch {
            XCTAssertEqual(error as? SeedError, .failed)
        }
        XCTAssertEqual(seeder.callCount, 1)
    }
}

private enum SeedError: Error {
    case failed
}

private final class DefaultDataSeederSpy: DefaultDataSeeding {
    // MARK: - Public Variables

    private(set) var callCount = 0

    // MARK: - Constructors

    init(error: Error? = nil) {
        self.error = error
    }

    // MARK: - Public Methods

    func seedDefaultData() async throws {
        callCount += 1
        if let error {
            throw error
        }
    }

    // MARK: - Private Variables

    private let error: Error?
}
