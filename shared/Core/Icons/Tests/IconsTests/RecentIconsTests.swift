import CoreUtilities
import Foundation
import XCTest
@testable import Icons

final class RecentIconsTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() {
        super.setUp()
        suiteName = "RecentIconsTests-\(UUID().uuidString)"
        storage = UserDefaultsStorage(defaults: UserDefaults(suiteName: suiteName) ?? .standard)
    }

    override func tearDown() {
        UserDefaults().removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - Tests

    func testRecordsNewestFirstWithoutDuplicates() {
        let record = makeRecordUseCase()

        record.execute(iconId: "salad")
        record.execute(iconId: "car")
        record.execute(iconId: "salad")

        XCTAssertEqual(GetRecentIconsUseCaseImpl(userDefaultsStorage: storage).execute(), ["salad", "car"])
    }

    func testKeepsOnlyTheNewestIcons() {
        let record = makeRecordUseCase(maxCount: 2)

        for iconId in ["salad", "car", "coffee"] {
            record.execute(iconId: iconId)
        }

        XCTAssertEqual(storage.recentIcons, ["coffee", "car"])
    }

    func testIgnoresThePlaceholderAndUnknownIds() {
        let record = makeRecordUseCase()

        record.execute(iconId: CatalogIconID.category)
        record.execute(iconId: "not-an-icon")
        record.execute(iconId: "")

        XCTAssertEqual(storage.recentIcons, [])
    }

    // MARK: - Private Variables

    private var suiteName = ""
    private var storage: UserDefaultsStorage!
}

// MARK: - Private Methods

private extension RecentIconsTests {
    func makeRecordUseCase(maxCount: Int = 12) -> RecordIconUsageUseCase {
        RecordIconUsageUseCaseImpl(
            userDefaultsStorage: storage,
            catalog: IconsTestSupport.catalog,
            maxCount: maxCount
        )
    }
}
