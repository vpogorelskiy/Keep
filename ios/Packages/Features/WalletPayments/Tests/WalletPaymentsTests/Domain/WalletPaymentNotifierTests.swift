import CoreUtilities
import WalletPaymentsApi
import XCTest
@testable import WalletPayments

@MainActor
final class WalletPaymentNotifierTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        authorization = FakeNotificationAuthorization()
        center = FakeNotificationCenter()
        sut = WalletPaymentNotifier(authorization: authorization, center: center)
    }

    // MARK: - Tests

    func testAllowed_postsOneNotificationThatOpensTheDraft() async throws {
        authorization.current = .allowed

        await sut.postPaymentSaved(notice)

        let request = try XCTUnwrap(center.requests.first)
        XCTAssertEqual(center.requests.count, 1)
        XCTAssertEqual(request.identifier, "draft-1")
        XCTAssertEqual(request.title, WalletPaymentNotificationContent(notice: notice).title)
        XCTAssertEqual(request.body, "RSD 580.00 · Lidl · Dinar card")
        XCTAssertEqual(request.draftId, "draft-1")
        XCTAssertEqual(request.threadIdentifier, "apple-pay-drafts")
    }

    func testQuiet_stillPosts() async {
        authorization.current = .quiet

        await sut.postPaymentSaved(notice)

        XCTAssertEqual(center.requests.count, 1)
    }

    func testDeniedOrNotAsked_postsNothing() async {
        for permission in [NotificationPermission.denied, .notDetermined] {
            authorization.current = permission

            await sut.postPaymentSaved(notice)

            XCTAssertTrue(center.requests.isEmpty, "\(permission)")
        }
    }

    func testPostingFailure_isSwallowedAfterLogging() async {
        authorization.current = .allowed
        center.error = TestError()

        await sut.postPaymentSaved(notice)

        XCTAssertTrue(center.requests.isEmpty)
    }

    // MARK: - Private Variables

    private var authorization: FakeNotificationAuthorization!
    private var center: FakeNotificationCenter!
    private var sut: WalletPaymentNotifier!
    private let notice = WalletPaymentNotice(
        draftId: "draft-1",
        amount: "RSD 580.00",
        merchant: "Lidl",
        category: nil,
        account: "Dinar card",
        issues: []
    )
}

private final class FakeNotificationCenter: NotificationPosting, @unchecked Sendable {
    var error: Error?
    private(set) var requests: [PaymentNotificationRequest] = []

    func add(_ request: PaymentNotificationRequest) async throws {
        if let error { throw error }
        requests.append(request)
    }
}
