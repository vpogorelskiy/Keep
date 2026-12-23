import HelpApi
import XCTest
@testable import Help

/// The previews the anchors show (Settings › Developer, ADR 0062).
@MainActor
final class FeatureTipPreviewsTests: XCTestCase {
    func testTip_WithoutPreview_IsTheTipItself() {
        let sut = FeatureTipPreviews()

        XCTAssertEqual(sut.tip(for: .splitReceipt).id, FeatureTipID.splitReceipt.rawValue)
    }

    func testStart_GivesTheTipAFreshID() {
        let sut = FeatureTipPreviews()

        sut.start(.splitReceipt)
        let first = sut.tip(for: .splitReceipt).id
        sut.start(.splitReceipt)
        let second = sut.tip(for: .splitReceipt).id

        XCTAssertNotEqual(first, FeatureTipID.splitReceipt.rawValue)
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(first.hasPrefix(FeatureTipID.splitReceipt.rawValue))
    }

    func testStart_LeavesTheOtherTipAlone() {
        let sut = FeatureTipPreviews()

        sut.start(.splitReceipt)

        XCTAssertEqual(sut.tip(for: .holdToSpeak).id, FeatureTipID.holdToSpeak.rawValue)
    }
}
