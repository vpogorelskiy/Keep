import Assets
import UIKit
import XCTest

final class CustomSymbolTests: XCTestCase {
    func testSplitSymbolLoadsAsASymbolImage() throws {
        let image = try XCTUnwrap(UIImage(named: Icons.Transactions.split, in: AssetsBundle.bundle, with: nil))
        XCTAssertTrue(image.isSymbolImage)

        let regular = UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)
        let black = UIImage.SymbolConfiguration(pointSize: 17, weight: .black)
        XCTAssertNotNil(image.applyingSymbolConfiguration(regular))
        XCTAssertNotNil(image.applyingSymbolConfiguration(black))
    }
}
