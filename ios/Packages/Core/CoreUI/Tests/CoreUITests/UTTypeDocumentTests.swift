import CoreUI
import UniformTypeIdentifiers
import XCTest

final class UTTypeDocumentTests: XCTestCase {
    func testAKnownIdentifier_IsThatType() {
        XCTAssertEqual(UTType.document(identifier: UTType.json.identifier, fileExtension: "keep"), .json)
    }

    func testWithoutAnIdentifier_TheFileExtensionNamesTheType() {
        XCTAssertEqual(UTType.document(identifier: nil, fileExtension: "keep").preferredFilenameExtension, "keep")
    }
}
