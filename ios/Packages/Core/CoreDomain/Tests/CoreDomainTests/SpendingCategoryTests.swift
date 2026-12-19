import Foundation
import XCTest
@testable import CoreDomain

final class SpendingCategoryTests: XCTestCase {
    func testLegacyColorIsIgnoredAndNoLongerWritten() throws {
        let json = Data(##"{"id":"root","name":"Food","color":"#FF0000"}"##.utf8)
        let category = try JSONDecoder().decode(SpendingCategory.self, from: json)
        XCTAssertEqual(category.type, .expense)
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(category)) as! [String: Any]
        XCTAssertNil(encoded["color"])
        XCTAssertEqual(encoded["name"] as? String, "Food")
    }
}
