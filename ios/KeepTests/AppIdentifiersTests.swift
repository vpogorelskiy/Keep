import StorageApi
import UniformTypeIdentifiers
import XCTest

/// The identifiers that reach the app from `Config/*.xcconfig` through Info.plist (ADR 0060). The app
/// hosts these tests, so `Bundle.main` is the built Debug app.
final class AppIdentifiersTests: XCTestCase {
    func testBuildSettingsAreExpandedInInfoPlist() {
        for key in ["KeepAppStoreID", "KeepDocumentType", "KeepICloudContainer", "KeepTipProductPrefix"] {
            let value = Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""

            XCTAssertFalse(value.isEmpty, key)
            XCTAssertFalse(value.contains("$("), "\(key): \(value)")
        }
    }

    /// The app declares the type it asks for, and opens it.
    func testDocumentTypeIsTheDeclaredOne() throws {
        let configured = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "KeepDocumentType") as? String)
        let exported = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "UTExportedTypeDeclarations") as? [[String: Any]])
        let opened = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "CFBundleDocumentTypes") as? [[String: Any]])

        XCTAssertEqual(exported.compactMap { $0["UTTypeIdentifier"] as? String }, [configured])
        XCTAssertEqual(opened.flatMap { $0["LSItemContentTypes"] as? [String] ?? [] }, [configured])
        XCTAssertEqual(AutomergeDocumentFileNaming.typeIdentifier(in: .main), configured)
        // The file pickers' type (`UTType.document`, CoreUI) is this one only when the system knows it.
        XCTAssertEqual(UTType(configured)?.identifier, configured)
    }

    /// Info.plist can't take the container from the build setting here, because it's a dictionary key.
    func testPublicDocumentsContainerIsTheConfiguredOne() throws {
        let containers = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "NSUbiquitousContainers") as? [String: Any])
        let configured = try XCTUnwrap(Bundle.main.object(forInfoDictionaryKey: "KeepICloudContainer") as? String)

        XCTAssertEqual(Array(containers.keys), [configured])
    }
}
