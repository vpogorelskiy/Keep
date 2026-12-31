import CoreDomain
import XCTest
import Assets
import CoreUtilities
import CurrenciesApi
import TestSupport
@testable import Currencies

@MainActor
final class CurrencyDetailsViewModelTests: XCTestCase {
    private var domain: TestCurrenciesDeps!
    private var deps: TestCurrenciesViewModelDeps!

    override func setUp() async throws {
        try await super.setUp()
        // Default RSD. EUR rate 0.008 → 1 EUR = 125 RSD.
        let eur = Currency(id: "EUR", name: "Euro", symbol: "€", country: "Eurozone", exchangeRate: 0.008)
        domain = TestCurrenciesDeps(currencies: [TestCurrencies.rsd, eur], defaultCurrencyId: "RSD")
        domain.preferences.seedPinsIfNeeded(["RSD"])
        deps = TestCurrenciesViewModelDeps(domain: domain)
    }

    override func tearDown() async throws {
        deps = nil
        domain = nil
        try await super.tearDown()
    }

    func testShowsRateInBothDirections() async {
        let sut = await loadedViewModel(TestCurrencies.eur)

        XCTAssertEqual(sut.unitLabel, "1 EUR")
        XCTAssertTrue(sut.rateValue?.hasSuffix(" RSD") == true)
        XCTAssertTrue(sut.rateValue?.hasPrefix("125") == true)
        XCTAssertTrue(sut.inverseRateValue?.hasSuffix(" EUR") == true)
    }

    // MARK: - Confirm

    func testConfirmIsDisabledWithoutChanges() async {
        let sut = await loadedViewModel(TestCurrencies.eur)

        XCTAssertFalse(sut.canSave)
        XCTAssertFalse(sut.save())
    }

    func testNothingIsStoredBeforeConfirm() async {
        let sut = await loadedViewModel(TestCurrencies.eur)

        sut.setCustomRateEnabled(true)
        sut.customRateText = "130"
        sut.isPinned = true

        XCTAssertTrue(sut.canSave)
        XCTAssertNil(domain.preferences.customRate(currencyId: "EUR", baseCode: "RSD"))
        XCTAssertFalse(domain.preferences.pinnedCurrencyIds.contains("EUR"))
    }

    func testRevertingAChangeDisablesConfirm() async {
        let sut = await loadedViewModel(TestCurrencies.eur)

        sut.isPinned = true
        XCTAssertTrue(sut.canSave)

        sut.isPinned = false
        XCTAssertFalse(sut.canSave)
    }

    // MARK: - Custom rate

    func testCustomRateIsStoredOnConfirmAndRestoredWhenReopened() async {
        let sut = await loadedViewModel(TestCurrencies.eur)
        sut.setCustomRateEnabled(true)
        sut.customRateText = "130"

        XCTAssertTrue(sut.save())

        XCTAssertEqual(domain.preferences.customRate(currencyId: "EUR", baseCode: "RSD"), 130)
        let reopened = await loadedViewModel(TestCurrencies.eur)
        XCTAssertTrue(reopened.isCustomRateEnabled)
        XCTAssertEqual(reopened.customRateText, "130")
        XCTAssertFalse(reopened.canSave)
    }

    func testTurningCustomRateOffRemovesItOnConfirm() async {
        domain.preferences.setCustomRate(130, currencyId: "EUR", baseCode: "RSD")
        let sut = await loadedViewModel(TestCurrencies.eur)

        sut.setCustomRateEnabled(false)
        XCTAssertEqual(domain.preferences.customRate(currencyId: "EUR", baseCode: "RSD"), 130)

        XCTAssertTrue(sut.save())
        XCTAssertNil(domain.preferences.customRate(currencyId: "EUR", baseCode: "RSD"))
    }

    func testInvalidCustomRateBlocksConfirmAndKeepsTheSavedRate() async {
        domain.preferences.setCustomRate(130, currencyId: "EUR", baseCode: "RSD")
        let sut = await loadedViewModel(TestCurrencies.eur)

        sut.customRateText = "0"

        XCTAssertEqual(sut.rateError, Strings.Currencies.exchangeRateError)
        XCTAssertEqual(sut.inverseRateValue, "—")
        XCTAssertFalse(sut.canSave)
        XCTAssertFalse(sut.save())
        XCTAssertEqual(domain.preferences.customRate(currencyId: "EUR", baseCode: "RSD"), 130)
    }

    func testEmptyCustomRateBlocksConfirmWithoutAnError() async {
        let sut = await loadedViewModel(TestCurrencies.eur)
        sut.setCustomRateEnabled(true)

        sut.customRateText = ""

        XCTAssertNil(sut.rateError)
        XCTAssertFalse(sut.canSave)
    }

    func testUntouchedPrefilledRateKeepsItsExactValue() async {
        let tiny = Currency(id: "VND", name: "Dong", symbol: "₫", country: "Vietnam", exchangeRate: 41_999.7)
        domain.store.storedCurrencies.append(tiny)
        let sut = await loadedViewModel(tiny)

        sut.setCustomRateEnabled(true)
        XCTAssertTrue(sut.canSave)
        XCTAssertTrue(sut.save())

        let stored = domain.preferences.customRate(currencyId: "VND", baseCode: "RSD")
        XCTAssertEqual(stored ?? 0, 1 / 41_999.7, accuracy: 1e-15)
    }

    // MARK: - Pin

    func testPinIsStoredOnConfirm() async {
        let sut = await loadedViewModel(TestCurrencies.eur)

        sut.isPinned = true
        XCTAssertTrue(sut.save())

        XCTAssertTrue(domain.preferences.pinnedCurrencyIds.contains("EUR"))
    }

    func testDefaultCurrencyHasNothingToConfirm() async {
        let sut = await loadedViewModel(TestCurrencies.rsd)

        XCTAssertTrue(sut.isDefault)
        XCTAssertTrue(sut.isPinToggleLocked)
        XCTAssertFalse(sut.canSave)
        XCTAssertEqual(sut.pinFooter, Strings.Currencies.defaultAlwaysPinned)
    }

    func testAccountsSectionListsAccountsInThisCurrency() async {
        deps.getAccounts.accounts = [
            Account.test(id: "a2", name: "Savings", currencyCode: "EUR", balance: 5),
            Account.test(id: "a1", name: "Revolut", currencyCode: "EUR", balance: 1),
            Account.test(id: "a3", name: "Cash", currencyCode: "RSD", balance: 100)
        ]

        let sut = await loadedViewModel(TestCurrencies.eur)

        XCTAssertEqual(sut.accounts.map(\.name), ["Revolut", "Savings"])
        XCTAssertEqual(sut.pinFooter, Strings.Currencies.accountsUseCurrency(2))
    }

    func testFailedReloadKeepsTheShownAccounts() async {
        deps.getAccounts.accounts = [Account.test(id: "a1", name: "Revolut", currencyCode: "EUR")]
        let sut = await loadedViewModel(TestCurrencies.eur)

        deps.getAccounts.error = URLError(.unknown)
        await sut.load()

        XCTAssertEqual(sut.accounts.map(\.name), ["Revolut"])
    }

    // MARK: - Default currency

    func testMakingDefaultHidesRatesAndLocksThePin() async {
        let sut = await loadedViewModel(TestCurrencies.eur)

        sut.makesDefault = true

        XCTAssertFalse(sut.isRateSectionVisible)
        XCTAssertTrue(sut.isPinToggleLocked)
        XCTAssertEqual(sut.pinFooter, Strings.Currencies.defaultAlwaysPinned)
        XCTAssertTrue(sut.canSave)
        XCTAssertTrue(deps.setDefault.receivedIds.isEmpty)
    }

    func testMakeDefaultGoesThroughTheUseCaseOnConfirm() async {
        let sut = await loadedViewModel(TestCurrencies.eur)
        sut.makesDefault = true

        XCTAssertTrue(sut.save())

        await waitUntil { self.deps.setDefault.receivedIds == ["EUR"] }
    }

    func testMakingDefaultIgnoresTheHiddenRateDraft() async {
        let sut = await loadedViewModel(TestCurrencies.eur)
        sut.setCustomRateEnabled(true)
        sut.customRateText = "0"

        sut.makesDefault = true
        XCTAssertTrue(sut.canSave)
        XCTAssertTrue(sut.save())

        await waitUntil { self.deps.setDefault.receivedIds == ["EUR"] }
        XCTAssertNil(domain.preferences.customRate(currencyId: "EUR", baseCode: "RSD"))
    }
}

// MARK: - Private Methods

private extension CurrencyDetailsViewModelTests {
    func loadedViewModel(_ currency: Currency) async -> CurrencyDetailsViewModel {
        let sut = CurrencyDetailsViewModel(deps: deps, currency: currency)
        await sut.load()
        return sut
    }
}
