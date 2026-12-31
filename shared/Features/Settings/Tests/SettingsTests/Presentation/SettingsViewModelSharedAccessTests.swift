import CoreUtilities
import CurrenciesApi
import Observation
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
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(suiteName, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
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

    /// Android's link: the address of the document the user picked.
    func testLinkedDocumentAddress_IsEnabled() {
        storage.set("content://com.example.documents/document/Budget.keep", forKey: .sharedDocumentAddress)

        let sut = makeSUT()

        XCTAssertEqual(sut.sharedAccessValue, "Enabled")
    }

    func testFileLinkedAfterOpening_EnabledOnRefresh() throws {
        let sut = makeSUT()
        try linkFile()

        sut.refreshCloudSharingStatus()

        XCTAssertEqual(sut.sharedAccessValue, "Enabled")
    }

    func testRefresh_InvalidatesWhatReadTheValue() throws {
        let sut = makeSUT()
        try linkFile()
        let invalidated = expectation(description: "readers of sharedAccessValue are invalidated")
        withObservationTracking {
            _ = sut.sharedAccessValue
        } onChange: {
            invalidated.fulfill()
        }

        sut.refreshCloudSharingStatus()

        wait(for: [invalidated], timeout: 1)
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
        SettingsViewModel(deps: SettingsViewModelTestDeps(storage: storage, appLockSettings: AppLockSettingsFake()))
    }

    /// Saves a link to a space file, as setting up sharing does.
    func linkFile() throws {
        let file = folder.appendingPathComponent("Budget.keep")
        try Data().write(to: file)
        storage.iCloudSharingBookmark = try file.bookmarkData()
    }
}

// MARK: - Fakes
