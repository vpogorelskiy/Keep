import HelpApi
import TipKit
import XCTest
@testable import Help

/// `FeatureTipID.tip`, the one map from ids to tip types that invalidation, testing overrides and the
/// anchors use (ADR 0062).
final class FeatureTipIDTests: XCTestCase {
    func testTip_HasTheIDsTipKitID() {
        for id in FeatureTipID.allCases {
            XCTAssertEqual(id.tip.id, id.rawValue, "\(id) maps to another tip")
        }
    }

    func testTip_EveryIDHasItsOwnTipType() {
        let typeNames = Set(FeatureTipID.allCases.map { String(describing: type(of: $0.tip)) })

        XCTAssertEqual(typeNames.count, FeatureTipID.allCases.count)
    }

    func testPreviewTip_HasThePreviewID_NoRules_AndIgnoresTheDailyLimit() {
        for id in FeatureTipID.allCases {
            let preview = id.tip(previewID: "preview-1")

            XCTAssertEqual(preview.id, "preview-1")
            XCTAssertTrue(preview.rules.isEmpty, "\(id): a preview shows at its next trigger")
            XCTAssertEqual(preview.options.count, 1, "\(id): IgnoresDisplayFrequency")
        }
    }

    func testTip_KeepsItsRules_AndTheDailyLimit() {
        for id in FeatureTipID.allCases {
            XCTAssertFalse(id.tip.rules.isEmpty, "\(id)")
            XCTAssertTrue(id.tip.options.isEmpty, "\(id)")
        }
    }
}
