import XCTest
@testable import Analytics

final class ReportableErrorTests: XCTestCase {
    func testDropsPathsDescriptionsAndUnderlyingErrors() {
        let error = NSError(
            domain: NSCocoaErrorDomain,
            code: NSFileReadNoSuchFileError,
            userInfo: [
                NSFilePathErrorKey: "/private/Mobile Documents/Family Budget.keep",
                NSLocalizedDescriptionKey: "The file “Family Budget.keep” couldn’t be opened.",
                NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: 2)
            ]
        )

        let report = ReportableError(error, metadata: ["layer": "automerge", "operation": "open"]).nsError

        XCTAssertEqual(report.domain, NSCocoaErrorDomain)
        XCTAssertEqual(report.code, NSFileReadNoSuchFileError)
        XCTAssertEqual(report.userInfo as? [String: String], ["layer": "automerge", "operation": "open"])
    }

    func testDropsTheValueADecodingErrorQuotes() {
        let error = DecodingError.dataCorrupted(
            .init(codingPath: [], debugDescription: "Expected Int but found Rent 1200")
        )

        let report = ReportableError(error, metadata: [:]).nsError

        XCTAssertTrue(report.userInfo.isEmpty)
        XCTAssertFalse(String(describing: report).contains("Rent"))
    }

    func testDropsTheUserInfoOfACustomError() {
        let report = ReportableError(ErrorWithDetails(), metadata: ["layer": "local_store"]).nsError

        XCTAssertEqual(report.domain, "Test.ErrorWithDetails")
        XCTAssertEqual(report.code, 7)
        XCTAssertEqual(report.userInfo as? [String: String], ["layer": "local_store"])
    }
}

private struct ErrorWithDetails: CustomNSError {
    static let errorDomain = "Test.ErrorWithDetails"

    let errorCode = 7
    let errorUserInfo: [String: Any] = [NSLocalizedDescriptionKey: "Account Savings not found"]
}
