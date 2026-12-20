import CoreUtilities
import CurrenciesApi
import FactoryKit
@testable import Settings
import SettingsApi
import StorageApi
import XCTest

/// The Shared access row's value: Enabled while the app syncs to a linked file, Disabled while it uses its own
/// storage. 1.0 doesn't show iCloud's sharing status there.
@MainActor
final class SettingsViewModelSharedAccessTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!
    private var folder: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "SettingsViewModelSharedAccessTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)
        let storage = storage!
        Container.shared.userDefaultsStorage.register { storage }
        Container.shared.appDateFormatter.register {
            AppDateFormatter(storage: storage, locale: Locale(identifier: "en_US"))
        }
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(suiteName, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        Container.shared.reset()
        defaults.removePersistentDomain(forName: suiteName)
        try FileManager.default.removeItem(at: folder)
        try super.tearDownWithError()
    }

    func testOwnStorage_IsDisabled() {
        let sut = makeSUT()

        XCTAssertEqual(sut.sharedAccessValue, "Disabled")
    }

    func testLinkedFile_IsEnabled() throws {
        try linkFile()

        let sut = makeSUT()

        XCTAssertEqual(sut.sharedAccessValue, "Enabled")
    }

    func testFileLinkedAfterOpening_EnabledOnRefresh() throws {
        let sut = makeSUT()
        try linkFile()

        sut.refreshCloudSharingStatus()

        XCTAssertEqual(sut.sharedAccessValue, "Enabled")
    }

    func testLinkRemoved_DisabledOnRefresh() throws {
        try linkFile()
        let sut = makeSUT()
        storage.iCloudSharingBookmark = nil

        sut.refreshCloudSharingStatus()

        XCTAssertEqual(sut.sharedAccessValue, "Disabled")
    }
}

// MARK: - Private Methods

private extension SettingsViewModelSharedAccessTests {
    func makeSUT() -> SettingsViewModel {
        SettingsViewModel(
            setDefaultCurrencyUseCase: NoOpUseCase(),
            configureCloudSharingUseCase: NoOpUseCase(),
            disableCloudSharingUseCase: NoOpUseCase(),
            eraseDataUseCase: NoOpUseCase(),
            seedDefaultDataUseCase: NoOpUseCase(),
            appLockSettings: AppLockSettingsFake()
        )
    }

    /// Saves a link to a space file, as setting up sharing does.
    func linkFile() throws {
        let file = folder.appendingPathComponent("Budget.keep")
        try Data().write(to: file)
        storage.iCloudSharingBookmark = try file.bookmarkData()
    }
}

// MARK: - Fakes

/// No-op implementation of the Settings use cases these tests don't exercise.
private struct NoOpUseCase: SetDefaultCurrencyUseCase, ConfigureCloudSharingUseCase,
    DisableCloudSharingUseCase, EraseDataUseCase, SeedDefaultDataUseCase {
    func execute() async throws {}
    func execute(currencyId: String) async {}
    func execute(folderURL: URL, fileName: String) async throws {}
    func execute(folderURL: URL) async throws {}
}
