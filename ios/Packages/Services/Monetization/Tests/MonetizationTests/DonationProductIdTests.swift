import Foundation
import MonetizationApi
import XCTest

final class DonationProductIdTests: XCTestCase {
    func testThreeTiers_InTheSheetsOrder() {
        XCTAssertEqual(DonationProductId.allCases, [.one, .ten, .twentyFive])
    }

    /// Beta and Release get their products from the prefix in their own Info.plist.
    func testProductIds_UseThePrefixOfTheBundle() throws {
        for prefix in [Constants.betaPrefix, Constants.productionPrefix] {
            let read = try XCTUnwrap(DonationProductId.productPrefix(in: try bundle(prefix: prefix)))

            XCTAssertEqual(
                DonationProductId.allCases.map { $0.productId(prefix: read) },
                ["1", "10", "25"].map { "\(prefix).\($0)" }
            )
        }
    }

    func testProductPrefix_MissingEmptyOrUnexpanded_IsNil() throws {
        XCTAssertNil(DonationProductId.productPrefix(in: try bundle(prefix: nil)))
        XCTAssertNil(DonationProductId.productPrefix(in: try bundle(prefix: "")))
        XCTAssertNil(DonationProductId.productPrefix(in: try bundle(prefix: "$(KEEP_TIP_PRODUCT_PREFIX)")))
    }

    func testTierOfAProduct_NeedsThePrefixAndTheTierToMatch() {
        let prefix = Constants.betaPrefix

        XCTAssertEqual(DonationProductId(productId: "\(prefix).10", prefix: prefix), .ten)
        XCTAssertNil(DonationProductId(productId: "\(Constants.productionPrefix).10", prefix: prefix))
        XCTAssertNil(DonationProductId(productId: "\(prefix).100", prefix: prefix))
    }

    /// The StoreKit test configuration sells exactly the production donation products, as consumables.
    func testStoreKitConfiguration_ListsTheThreeConsumables() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Products", withExtension: "storekit"))
        let configuration = try JSONDecoder().decode(StoreKitConfiguration.self, from: Data(contentsOf: url))

        XCTAssertEqual(
            configuration.products.map(\.productID),
            DonationProductId.allCases.map { $0.productId(prefix: Constants.productionPrefix) }
        )
        XCTAssertEqual(Set(configuration.products.map(\.type)), ["Consumable"])
        XCTAssertTrue(configuration.nonConsumableProducts.isEmpty)
        XCTAssertTrue(configuration.subscriptionGroups.isEmpty)
    }
}

// MARK: - Private Methods

private extension DonationProductIdTests {
    enum Constants {
        static let betaPrefix = "com.keep.beta.tip"
        static let productionPrefix = "com.vpogorelskiy.keep.tip"
    }

    /// A bundle on disk whose Info.plist has only `KeepTipProductPrefix` (or nothing).
    func bundle(prefix: String?) throws -> Bundle {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        var info: [String: String] = [:]
        info["KeepTipProductPrefix"] = prefix
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: url.appendingPathComponent("Info.plist"))
        return try XCTUnwrap(Bundle(url: url))
    }
}

// MARK: - StoreKit configuration

/// The parts of a `.storekit` file the test reads.
private struct StoreKitConfiguration: Decodable {
    struct Product: Decodable {
        let productID: String
        let type: String
    }

    struct Group: Decodable {}

    let products: [Product]
    let nonConsumableProducts: [Product]
    let subscriptionGroups: [Group]
}
