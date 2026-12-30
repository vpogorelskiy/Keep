@testable import CoreUI
import XCTest

/// The UI-test reset clears the same iCloud container as the storage uses: same Info.plist key.
final class UITestLaunchContainerTests: XCTestCase {
    func testContainerComesFromTheBundle() throws {
        XCTAssertEqual(UITestLaunchConfigurator.iCloudContainerIdentifier(in: try bundle(container: "iCloud.example")), "iCloud.example")
    }

    func testContainerMissingEmptyOrUnexpanded_IsNil() throws {
        XCTAssertNil(UITestLaunchConfigurator.iCloudContainerIdentifier(in: try bundle(container: nil)))
        XCTAssertNil(UITestLaunchConfigurator.iCloudContainerIdentifier(in: try bundle(container: "")))
        XCTAssertNil(UITestLaunchConfigurator.iCloudContainerIdentifier(in: try bundle(container: "$(KEEP_ICLOUD_CONTAINER)")))
    }
}

// MARK: - Private Methods

private extension UITestLaunchContainerTests {
    /// A bundle on disk whose Info.plist has only `KeepICloudContainer` (or nothing).
    func bundle(container: String?) throws -> Bundle {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        var info: [String: String] = [:]
        info["KeepICloudContainer"] = container
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: url.appendingPathComponent("Info.plist"))
        return try XCTUnwrap(Bundle(url: url))
    }
}
