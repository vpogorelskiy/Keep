@testable import AppUI
import XCTest

/// When `MainTabView` shows the incoming-file sheet: in place of Settings or nothing, never over a form.
final class IncomingFileSheetPresentationTests: XCTestCase {
    func testActive_NothingPresented_PresentsTheSheet() {
        XCTAssertEqual(SheetDestination.changeForIncomingFile(isActive: true, presented: nil), .present(.incomingFile))
    }

    func testActive_SettingsPresented_ReplacesIt() {
        XCTAssertEqual(SheetDestination.changeForIncomingFile(isActive: true, presented: .settings), .present(.incomingFile))
    }

    func testActive_FormPresented_Waits() {
        XCTAssertEqual(
            SheetDestination.changeForIncomingFile(isActive: true, presented: .transaction(destination: .add(prefill: nil))),
            .keep
        )
    }

    func testActive_AlreadyPresented_Keeps() {
        XCTAssertEqual(SheetDestination.changeForIncomingFile(isActive: true, presented: .incomingFile), .keep)
    }

    func testDone_ClosesTheSheetButNothingElse() {
        XCTAssertEqual(SheetDestination.changeForIncomingFile(isActive: false, presented: .incomingFile), .dismiss)
        XCTAssertEqual(SheetDestination.changeForIncomingFile(isActive: false, presented: .settings), .keep)
    }
}
