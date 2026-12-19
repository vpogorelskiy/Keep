import StorageApi
import UniformTypeIdentifiers
import XCTest

/// The identifiers StorageApi takes from the build: the iCloud container and the `.keep` file type.
final class AutomergeICloudConfigurationTests: XCTestCase {
    func testContainerComesFromTheBundle() throws {
        XCTAssertEqual(AutomergeICloudConfiguration.containerIdentifier(in: try bundle(container: "iCloud.example")), "iCloud.example")
    }

    func testDocumentTypeComesFromTheBundle() throws {
        let bundle = try bundle(container: "com.example.document", key: "KeepDocumentType")

        XCTAssertEqual(UTType.keepDocumentIdentifier(in: bundle), "com.example.document")
        XCTAssertNil(UTType.keepDocumentIdentifier(in: try self.bundle(container: nil)))
    }

    func testContainerMissingEmptyOrUnexpanded_IsNil() throws {
        XCTAssertNil(AutomergeICloudConfiguration.containerIdentifier(in: try bundle(container: nil)))
        XCTAssertNil(AutomergeICloudConfiguration.containerIdentifier(in: try bundle(container: "")))
        XCTAssertNil(AutomergeICloudConfiguration.containerIdentifier(in: try bundle(container: "$(KEEP_ICLOUD_CONTAINER)")))
    }
}

// MARK: - Private Methods

private extension AutomergeICloudConfigurationTests {
    /// A bundle on disk whose Info.plist has only `key` (or nothing).
    func bundle(
        container: String?,
        key: String = "KeepICloudContainer"
    ) throws -> Bundle {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        var info: [String: String] = [:]
        info[key] = container
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: url.appendingPathComponent("Info.plist"))
        return try XCTUnwrap(Bundle(url: url))
    }
}
