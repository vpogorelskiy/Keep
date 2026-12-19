import Analytics
import CoreDomain
import CoreUtilities
import CurrenciesApi
import WalletPaymentsApi
import XCTest
@testable import WalletPayments

@MainActor
final class WalletPaymentRunnerTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        deps = FakeRunnerDeps()
        deps.builderDeps.accounts.result = .success([rsdAccount])
        deps.builderDeps.defaultAccount.result = .success(rsdAccount)
        deps.builderDeps.currencies.result = .success([
            Currency(id: "RSD", name: "Dinar", symbol: "RSD", country: "RS", exchangeRate: 117)
        ])
    }

    // MARK: - Setup check

    func testEmptyRun_isTheSetupCheck_savesNothingAndAnswersConnected() async throws {
        let answer = try await run(amountText: nil, merchant: "", card: "  ")

        XCTAssertEqual(answer, .connected)
        XCTAssertTrue(deps.save.saved.isEmpty)
        XCTAssertTrue(deps.notifier.notices.isEmpty)
        XCTAssertEqual(deps.setup.progress.shortcutTestedAt, now)
        XCTAssertNil(deps.setup.progress.firstPaymentAt)
        XCTAssertEqual(deps.spyAnalytics.events, [.walletPayment(outcome: .setupCheck)])
        XCTAssertTrue(deps.builderDeps.cards.cards().isEmpty)
    }

    // MARK: - Payment

    func testPayment_savesTheDraftThenNotifies() async throws {
        let answer = try await run(amountText: "580\u{A0}RSD", merchant: "Lidl", card: "DebitMastercard")

        XCTAssertEqual(answer, .saved)
        let draft = try XCTUnwrap(deps.save.saved.first)
        XCTAssertEqual(draft.transaction.fromAmount, Amount(string: "580"))
        XCTAssertEqual(draft.transaction.fromAccountId, rsdAccount.id)
        XCTAssertNil(draft.transaction.description)
        XCTAssertEqual(draft.walletMerchant, "Lidl")
        XCTAssertEqual(draft.transaction.date, now)
        XCTAssertEqual(deps.notifier.notices, [
            WalletPaymentNotice(
                draftId: draft.id,
                amount: CurrencyFormatter.format(amount: 580, currencyCode: "RSD", locale: Locale(identifier: "en_US")),
                merchant: "Lidl",
                category: nil,
                account: rsdAccount.name,
                issues: []
            )
        ])
        XCTAssertEqual(deps.spyAnalytics.events, [.walletPayment(outcome: .saved)])
    }

    func testPayment_LearnedMerchant_TheNoticeShowsItsCategory() async throws {
        deps.builderDeps.merchants.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "groceries"))]
        deps.builderDeps.categories.result = .success([SpendingCategory(id: "groceries", name: "Groceries")])

        _ = try await run(amountText: "580\u{A0}RSD", merchant: "Lidl", card: "DebitMastercard")

        XCTAssertEqual(deps.save.saved.first?.transaction.categoryId, "groceries")
        XCTAssertEqual(deps.notifier.notices.first?.category, "Groceries")
    }

    func testPayment_ticksTestedAndFirstPayment_keepingTheFirstDates() async throws {
        let later = now.addingTimeInterval(60)
        _ = try await run(amountText: "580\u{A0}RSD", merchant: "Lidl", card: "Visa")
        _ = try await run(amountText: "125\u{A0}RSD", merchant: "Lidl", card: "Visa", at: later)

        XCTAssertEqual(deps.setup.progress.shortcutTestedAt, now)
        XCTAssertEqual(deps.setup.progress.firstPaymentAt, now)
    }

    func testBackgroundTaskEndsOnEveryPath() async throws {
        _ = try await run(amountText: "580\u{A0}RSD", merchant: "Lidl", card: "Visa")
        XCTAssertEqual(deps.tasks.begun, 1)
        XCTAssertEqual(deps.tasks.ended, 1)

        deps.save.error = TestError()
        _ = try? await run(amountText: "580\u{A0}RSD", merchant: "Lidl", card: "Visa")
        XCTAssertEqual(deps.tasks.begun, 2)
        XCTAssertEqual(deps.tasks.ended, 2)
    }

    // MARK: - Failure paths

    func testStoreFailure_throwsWithWhatWalletSent_andTracksIt() async {
        deps.save.error = TestError()

        do {
            _ = try await run(amountText: "580\u{A0}RSD", merchant: "Lidl", card: "Visa")
            XCTFail("Expected the run to throw")
        } catch let error as WalletPaymentNotSavedError {
            let amount = CurrencyFormatter.format(amount: 580, currencyCode: "RSD", locale: Locale(identifier: "en_US"))
            XCTAssertEqual(error.details, "Visa, \(amount), Lidl")
        } catch {
            XCTFail("Unexpected error \(error)")
        }
        XCTAssertTrue(deps.notifier.notices.isEmpty)
        XCTAssertNil(deps.setup.progress.firstPaymentAt)
        XCTAssertEqual(deps.spyAnalytics.events.map(\.name), ["error_occurred", "wallet_payment"])
        XCTAssertEqual(deps.spyAnalytics.events.first?.parameters["layer"], AnalyticsErrorLayer.localStore.rawValue)
        XCTAssertEqual(deps.spyAnalytics.events.last, .walletPayment(outcome: .notSaved))
    }

    func testUnreadableAmount_isSavedAndTheNotificationSaysSo() async throws {
        _ = try await run(amountText: "abc", merchant: "Lidl", card: "Visa")

        XCTAssertEqual(deps.save.saved.count, 1)
        XCTAssertEqual(deps.notifier.notices.first?.amount, nil)
        XCTAssertEqual(deps.notifier.notices.first?.issues, [.amountUnreadable])
        XCTAssertEqual(deps.spyAnalytics.events, [.walletPayment(outcome: .amountUnreadable)])
    }

    func testNoAccount_notifiesWithTheAmountAsPaid() async throws {
        deps.builderDeps.accounts.result = .failure(TestError())

        _ = try await run(amountText: "580\u{A0}RSD", merchant: "Lidl", card: "Visa")

        let notice = try XCTUnwrap(deps.notifier.notices.first)
        XCTAssertEqual(notice.amount, CurrencyFormatter.format(amount: 580, currencyCode: "RSD", locale: Locale(identifier: "en_US")))
        XCTAssertNil(notice.account)
        XCTAssertEqual(notice.issues, [.noAccount])
        XCTAssertEqual(deps.spyAnalytics.events, [.walletPayment(outcome: .noAccount)])
    }

    func testNoRate_notifiesWithoutAnAmount() async throws {
        _ = try await run(amountText: "12.50\u{A0}EUR", merchant: "Lidl", card: "Visa")

        XCTAssertEqual(deps.save.saved.first?.transaction.fromAmount, .zero)
        XCTAssertNil(deps.notifier.notices.first?.amount)
        XCTAssertEqual(deps.notifier.notices.first?.issues, [.noRate])
        XCTAssertEqual(deps.spyAnalytics.events, [.walletPayment(outcome: .noRate)])
    }

    // MARK: - Private Variables

    private var deps: FakeRunnerDeps!
    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let rsdAccount = Account(id: "rsd", name: "Dinar card", type: .bankAccount, currencyCode: "RSD")
}

// MARK: - Private Methods

private extension WalletPaymentRunnerTests {
    func run(
        amountText: String?,
        merchant: String?,
        card: String?,
        at date: Date? = nil
    ) async throws -> WalletPaymentAnswer {
        let runner = WalletPaymentRunner(deps: deps, locale: Locale(identifier: "en_US"))
        return try await runner.run(
            WalletPayment(amountText: amountText, merchant: merchant, card: card),
            now: date ?? now
        )
    }
}
