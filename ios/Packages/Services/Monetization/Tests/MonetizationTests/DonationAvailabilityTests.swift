import Foundation
import MonetizationApi
import XCTest
@testable import Monetization

final class DonationAvailabilityTests: XCTestCase {
    func testYesAndNo_AreReadAsTheyAre() throws {
        XCTAssertEqual(DonationAvailability.isEnabled(in: try bundle(value: "YES")), true)
        XCTAssertEqual(DonationAvailability.isEnabled(in: try bundle(value: "NO")), false)
    }

    /// A build mistake: the switch is unreadable rather than guessed.
    func testMissingUnexpandedOrOtherValue_IsNil() throws {
        for value in [nil, "", "$(KEEP_TIPS_ENABLED)", "yes", "1"] {
            XCTAssertNil(DonationAvailability.isEnabled(in: try bundle(value: value)), "\(value ?? "nil")")
        }
    }

    /// The services treat an unreadable switch as off, so Release never shows a Support Keep with no products.
    func testServicesSwitch_UnreadableValue_IsOff() throws {
        XCTAssertFalse(DonationAvailability.isEnabledLogging(in: try bundle(value: nil)))
        XCTAssertFalse(DonationAvailability.isEnabledLogging(in: try bundle(value: "NO")))
        XCTAssertTrue(DonationAvailability.isEnabledLogging(in: try bundle(value: "YES")))
    }
}

// MARK: - Private Methods

private extension DonationAvailabilityTests {
    /// A bundle on disk whose Info.plist has only `KeepTipsEnabled` (or nothing).
    func bundle(value: String?) throws -> Bundle {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        var info: [String: String] = [:]
        info["KeepTipsEnabled"] = value
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: url.appendingPathComponent("Info.plist"))
        return try XCTUnwrap(Bundle(url: url))
    }
}
