import CoreUtilities
import UserNotifications
import WalletPaymentsApi
import XCTest
@testable import WalletPayments

@MainActor
final class UserNotificationWalletPaymentNotifierTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        authorization = FakeNotificationAuthorization()
        center = FakeNotificationCenter()
        sut = UserNotificationWalletPaymentNotifier(authorization: authorization, center: center)
    }

    // MARK: - Tests

    func testAllowed_postsOneNotificationThatOpensTheDraft() async throws {
        authorization.current = .allowed

        await sut.postPaymentSaved(notice)

        let request = try XCTUnwrap(center.requests.first)
        XCTAssertEqual(center.requests.count, 1)
        XCTAssertEqual(request.identifier, "draft-1")
        XCTAssertEqual(request.content.title, WalletPaymentNotificationContent(notice: notice).title)
        XCTAssertEqual(request.content.body, "RSD 580.00 · Lidl · Dinar card")
        XCTAssertEqual(DraftNotification.draftId(from: request.content.userInfo), "draft-1")
        XCTAssertEqual(request.content.threadIdentifier, "apple-pay-drafts")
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
    private var sut: UserNotificationWalletPaymentNotifier!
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
    private(set) var requests: [UNNotificationRequest] = []

    func add(_ request: UNNotificationRequest) async throws {
        if let error { throw error }
        requests.append(request)
    }
}
