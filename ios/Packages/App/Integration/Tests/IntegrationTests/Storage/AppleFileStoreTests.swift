@testable import AppleFileStorage
@testable import AutomergeStore
import AutomergeStoreApi
import Combine
import CoreDomain
import CoreUtilities
import StorageApi
import XCTest

final class AppleFileStoreTests: XCTestCase {
    var sut: AutomergeStoreImpl!
    var tempDirectory: URL!
    var testFileURL: URL!
    var fileManager: FileManager!
    var mockDefaults: MockUserDefaultsStorage!
    var cancellables: Set<AnyCancellable> = []

    override func setUp() {
        super.setUp()
        fileManager = FileManager.default
        mockDefaults = MockUserDefaultsStorage()

        tempDirectory = fileManager.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)

        try? fileManager.createDirectory(at: tempDirectory, withIntermediateDirectories: true)

        testFileURL = tempDirectory.appendingPathComponent("test.\(AutomergeDocumentFileNaming.fileExtension)")
        sut = AutomergeStoreImpl.appleFiles(
            fileURLOverride: testFileURL,
            bookmarks: BookmarkStore(userDefaultsStorage: mockDefaults),
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
    }

    override func tearDown() {
        sut = nil
        cancellables.removeAll()

        if let tempDirectory = tempDirectory {
            try? fileManager.removeItem(at: tempDirectory)
        }

        super.tearDown()
    }

    func testSaveAndFetchSingleAccount() async throws {
        try await sut.configure()

        let account = Account(
            id: "test-123",
            name: "Test Account",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 100.0,
            transactionsBalance: 100.0
        )

        try await sut.save(account, id: account.id)
        let fetched: Account? = try await sut.fetch(id: account.id)

        XCTAssertNotNil(fetched)
        XCTAssertEqual(fetched?.id, account.id)
        XCTAssertEqual(fetched?.name, account.name)
    }

    func testOpenExistingSharedFile_ReplacesDocument_ReportsEverythingAsChanged() async throws {
        try await sut.configure()

        let sharedURL = tempDirectory.appendingPathComponent("shared.\(AutomergeDocumentFileNaming.fileExtension)")

        let sharedWriter = AutomergeStoreImpl.appleFiles(
            fileURLOverride: sharedURL,
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
        try await sharedWriter.configure()

        let account = Account(
            id: "shared-1",
            name: "Shared Account",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 10,
            transactionsBalance: 10
        )
        try await sharedWriter.save(account, id: account.id)

        sut.markReflected(try XCTUnwrap(sut.documentVersion))

        try await sut.openExistingSharedFile(url: sharedURL)

        let fetched: Account? = try await sut.fetch(id: account.id)
        XCTAssertEqual(fetched?.name, account.name)
        XCTAssertEqual(sut.changesSinceLastReflected(), .all)
    }

    func testConfigureSharedFile_CopiesLocalSnapshot_ToSharedPath_SetsBookmark() async throws {
        try await sut.configure()

        let account = Account(
            id: "local-1",
            name: "Local Account",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 1,
            transactionsBalance: 1
        )
        try await sut.save(account, id: account.id)

        let sharedFolder = tempDirectory.appendingPathComponent("SharedFolder", isDirectory: true)
        try fileManager.createDirectory(at: sharedFolder, withIntermediateDirectories: true)

        try await sut.configureSharedFile(folderURL: sharedFolder, fileName: "MyShared")

        let bookmark: Data? = mockDefaults.value(forKey: UserDefaultsKey.iCloudSharingBookmark.rawValue)
        XCTAssertNotNil(bookmark)

        let expectedSharedURL = sharedFolder.appendingPathComponent("MyShared.\(AutomergeDocumentFileNaming.fileExtension)")
        XCTAssertTrue(fileManager.fileExists(atPath: expectedSharedURL.path))

        let reader = AutomergeStoreImpl.appleFiles(
            fileURLOverride: expectedSharedURL,
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
        try await reader.configure()

        let fetched: Account? = try await reader.fetch(id: account.id)
        XCTAssertEqual(fetched?.name, account.name)
    }

    func testExternalUpdate_WhenAppActive_MergeOccurs_ExternalChangesPublished() async throws {
        try await sut.configure()

        let sharedFolder = tempDirectory.appendingPathComponent("SharedFolder2", isDirectory: true)
        try fileManager.createDirectory(at: sharedFolder, withIntermediateDirectories: true)

        try await sut.configureSharedFile(folderURL: sharedFolder, fileName: "Shared")

        guard let sharedURL = sut.sharingFileURL else {
            return XCTFail("Expected sharingFileURL to be set after configureSharedFile")
        }

        let externalWriter = AutomergeStoreImpl.appleFiles(
            fileURLOverride: sharedURL,
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
        try await externalWriter.configure()

        let accountB = Account(
            id: "external-1",
            name: "External Account",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 2,
            transactionsBalance: 2
        )
        try await externalWriter.save(accountB, id: accountB.id)

        let externalChange = expectation(description: "externalChangesPublisher emits after merge")
        sut.externalChangesPublisher
            .sink { _ in externalChange.fulfill() }
            .store(in: &cancellables)

        try await sut._test_simulateExternalChange(from: sharedURL)

        let fetched: Account? = try await sut.fetch(id: accountB.id)
        XCTAssertEqual(fetched?.name, accountB.name)

        await fulfillment(of: [externalChange], timeout: 2.0)
    }

    func testDisableSharing_WritesCurrentDoc_ToLocalFile() async throws {
        try await sut.configure()

        let sharedFolder = tempDirectory.appendingPathComponent("SharedFolder4", isDirectory: true)
        try fileManager.createDirectory(at: sharedFolder, withIntermediateDirectories: true)
        try await sut.configureSharedFile(folderURL: sharedFolder, fileName: "Shared")

        let account = Account(
            id: "during-sharing",
            name: "During Sharing",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 3,
            transactionsBalance: 3
        )
        try await sut.save(account, id: account.id)

        try await sut.disableSharing()

        XCTAssertNil(sut.sharingFileURL)

        // After disableSharing, data is written back to the fileURLOverride (testFileURL)
        let reader = AutomergeStoreImpl.appleFiles(
            fileURLOverride: testFileURL,
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
        try await reader.configure()
        let fetched: Account? = try await reader.fetch(id: account.id)
        XCTAssertEqual(fetched?.name, account.name)
    }

    // Launch with a bookmark: data loads from the shared file and sharing stays active.
    func testNextLaunch_WithBookmark_LoadsSharedFile_KeepsSharing() async throws {
        let sharedURL = tempDirectory.appendingPathComponent("shared-premium.\(AutomergeDocumentFileNaming.fileExtension)")

        let writer = AutomergeStoreImpl.appleFiles(
            fileURLOverride: sharedURL,
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
        try await writer.configure()

        let account = Account(
            id: "premium-1",
            name: "Premium Account",
            type: .cash,
            currencyCode: "USD",
            initialBalance: 5,
            transactionsBalance: 5
        )
        try await writer.save(account, id: account.id)

        let bookmark = try sharedURL.bookmarkData(
            options: [.minimalBookmark],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        mockDefaults.set(bookmark, forKey: .iCloudSharingBookmark)

        let newStore = AutomergeStoreImpl.appleFiles(
            bookmarks: BookmarkStore(userDefaultsStorage: mockDefaults),
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
        try await newStore.configure()

        let fetched: Account? = try await newStore.fetch(id: account.id)
        XCTAssertEqual(fetched?.name, account.name)
        XCTAssertNotNil(newStore.sharingFileURL)
    }
}
