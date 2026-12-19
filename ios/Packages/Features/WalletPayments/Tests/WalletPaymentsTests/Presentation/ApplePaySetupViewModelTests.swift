import Analytics
import CoreDomain
import CoreUtilities
import TestSupport
import WalletPaymentsApi
import XCTest
@testable import WalletPayments

@MainActor
final class ApplePaySetupViewModelTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        deps = FakeSetupViewModelDeps()
        deps.accounts.result = .success([dinar, euro])
        sut = ApplePaySetupViewModel(deps: deps) { [unowned self] in self.now }
    }

    // MARK: - Checklist

    func testNewUser_nothingDone_noCards() async {
        await sut.reload()

        XCTAssertEqual(sut.state.done, [])
        XCTAssertFalse(sut.state.showsCards)
        XCTAssertTrue(sut.state.canAddShortcut)
    }

    func testTestedRun_ticksAddAndTest() async {
        deps.setup.record(.shortcutTested, at: now)

        await sut.reload()

        XCTAssertEqual(sut.state.done, [.addShortcut, .testShortcut])
    }

    func testFirstPayment_ticksEverythingButNotifications_andShowsCards() async {
        deps.cards.record(cardName: "DebitMastercard")
        deps.setup.record(.firstPayment, at: now)

        await sut.reload()

        XCTAssertEqual(sut.state.done, [.addShortcut, .testShortcut, .turnOnAutomation, .firstPayment])
        XCTAssertTrue(sut.state.showsCards)
    }

    func testNotificationsTickOnlyWhenAllowed() async {
        deps.notifications.current = .quiet
        await sut.reload()
        XCTAssertFalse(sut.state.done.contains(.allowNotifications))

        deps.notifications.current = .allowed
        await sut.reload()
        XCTAssertTrue(sut.state.done.contains(.allowNotifications))
    }

    func testARunWhileOpen_updatesTheScreen() async {
        let started = Task { await sut.start() }
        defer { started.cancel() }
        await waitUntil { self.sut.state.canAddShortcut }

        deps.setup.record(.shortcutTested, at: now)

        await waitUntil { self.sut.state.done.contains(.testShortcut) }
    }

    func testCardBeforeAFirstPayment_staysHidden() async {
        // A card is remembered before its draft is saved, so a failed save leaves one without a
        // first payment.
        deps.cards.record(cardName: "Visa")

        await sut.reload()

        XCTAssertEqual(sut.state.cards.map(\.name), ["Visa"])
        XCTAssertFalse(sut.state.showsCards)
    }

    // MARK: - Merchants

    func testMerchantsRow_showsAfterTheFirstPayment_alsoWithoutMerchants() async {
        await sut.reload()
        XCTAssertFalse(sut.state.showsMerchants)

        deps.setup.record(.firstPayment, at: now)
        await sut.reload()

        XCTAssertTrue(sut.state.showsMerchants)
        XCTAssertEqual(sut.state.merchantCount, 0)
    }

    func testMerchantsRow_countFollowsTheStore() async throws {
        deps.merchants.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "groceries"))]
        let started = Task { await sut.start() }
        defer { started.cancel() }
        await waitUntil { self.sut.state.merchantCount == 1 }

        deps.merchants.stored.append(try XCTUnwrap(MerchantCategory(merchant: "Pet Zone Sm", categoryId: "pets")))

        await waitUntil { self.sut.state.merchantCount == 2 }
        await sut.reload()
        XCTAssertEqual(sut.state.merchantCount, 2, "a reload keeps the count")
    }

    // MARK: - Loading

    func testOverlappingLoads_theNewestWins() async {
        let (released, release) = AsyncStream<Void>.makeStream()
        deps.accounts.gate = {
            for await _ in released { break }
        }
        let older = Task { await sut.reload() }
        await waitUntil { self.deps.accounts.gate == nil }
        deps.setup.record(.firstPayment, at: now)
        deps.cards.record(cardName: "Visa")
        await sut.reload()

        release.yield()
        await older.value

        XCTAssertTrue(sut.state.done.contains(.firstPayment))
        XCTAssertEqual(sut.state.cards.map(\.name), ["Visa"])
    }

    func testCancelledLoad_keepsTheScreenAndTracksNothing() async {
        deps.setup.record(.firstPayment, at: now)
        deps.cards.record(cardName: "Visa")
        await sut.reload()
        let shown = sut.state
        deps.accounts.result = .failure(CancellationError())

        await sut.reload()

        XCTAssertEqual(sut.state, shown)
        XCTAssertTrue(deps.spyAnalytics.events.isEmpty)
    }

    // MARK: - Buttons

    func testAddShortcut_opensTheLinkAndTicks() async {
        let url = await sut.tapped(.addShortcut)
        await sut.reload()

        XCTAssertEqual(url, deps.shortcutLink)
        XCTAssertEqual(deps.setup.progress.shortcutAddedAt, now)
        XCTAssertTrue(sut.state.done.contains(.addShortcut))
        XCTAssertEqual(deps.spyAnalytics.events, [.applePaySetupTapped(step: .addShortcut)])
    }

    func testAddShortcut_withoutALink_opensNothingAndDoesntTick() async {
        deps.shortcutLink = nil
        await sut.reload()

        let url = await sut.tapped(.addShortcut)

        XCTAssertNil(url)
        XCTAssertFalse(sut.state.canAddShortcut)
        XCTAssertNil(deps.setup.progress.shortcutAddedAt)
    }

    func testTestShortcut_opensShortcutsWithoutTicking() async {
        let url = await sut.tapped(.testShortcut)

        XCTAssertEqual(url?.absoluteString, "shortcuts://")
        XCTAssertNil(deps.setup.progress.shortcutTestedAt)
    }

    func testTurnOnAutomation_opensTheAutomationPageAndTicks() async {
        let url = await sut.tapped(.turnOnAutomation)

        XCTAssertEqual(url?.absoluteString, "shortcuts://automations")
        XCTAssertEqual(deps.setup.progress.automationOpenedAt, now)
    }

    func testAllowNotifications_asksThenTicks() async {
        let url = await sut.tapped(.allowNotifications)

        XCTAssertNil(url)
        XCTAssertEqual(deps.notifications.fullRequests, 1)
        XCTAssertTrue(sut.state.done.contains(.allowNotifications))
    }

    func testAllowNotifications_whenDenied_opensSettingsInsteadOfAsking() async {
        deps.notifications.current = .denied

        let url = await sut.tapped(.allowNotifications)

        XCTAssertEqual(url, deps.notificationSettingsURL)
        XCTAssertEqual(deps.notifications.fullRequests, 0)
    }

    // MARK: - Cards

    func testCards_showAssignedAccountOrDefault() async {
        deps.cards.record(cardName: "Visa")
        deps.cards.record(cardName: "DebitMastercard")
        deps.cards.assign(accountId: dinar.id, toCard: "DebitMastercard")

        await sut.reload()

        XCTAssertEqual(sut.state.cards, [
            ApplePayCardRow(name: "DebitMastercard", accountId: dinar.id, accountName: dinar.name),
            ApplePayCardRow(name: "Visa", accountId: nil, accountName: nil)
        ])
        XCTAssertEqual(sut.state.accounts.map(\.id), [dinar.id, euro.id])
    }

    func testAssign_changesTheCardsAccount() async {
        deps.cards.record(cardName: "Visa")

        await sut.assign(accountId: euro.id, toCard: "Visa")
        XCTAssertEqual(sut.state.cards.first?.accountName, euro.name)

        await sut.assign(accountId: nil, toCard: "Visa")
        XCTAssertNil(sut.state.cards.first?.accountId)
    }

    func testDeletedAccount_cardFollowsTheDefault() async {
        deps.cards.record(cardName: "Visa")
        deps.cards.assign(accountId: "gone", toCard: "Visa")

        await sut.reload()

        XCTAssertEqual(sut.state.cards.first, ApplePayCardRow(name: "Visa", accountId: nil, accountName: nil))
    }

    func testUnreadableAccounts_keepAssignmentsAndTrackTheError() async {
        deps.cards.record(cardName: "Visa")
        deps.cards.assign(accountId: dinar.id, toCard: "Visa")
        deps.accounts.result = .failure(TestError())

        await sut.reload()

        XCTAssertEqual(sut.state.cards.first, ApplePayCardRow(name: "Visa", accountId: dinar.id, accountName: nil))
        XCTAssertEqual(deps.cards.cards().first?.accountId, dinar.id)
        XCTAssertEqual(deps.spyAnalytics.events.map(\.name), ["error_occurred"])
    }

    // MARK: - Private Variables

    private var deps: FakeSetupViewModelDeps!
    private var sut: ApplePaySetupViewModel!
    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let dinar = Account(id: "rsd", name: "Dinar card", type: .bankAccount, currencyCode: "RSD")
    private let euro = Account(id: "eur", name: "Euro card", type: .bankAccount, currencyCode: "EUR")
}
