import CoreDomain
import XCTest
import Assets
import CoreUtilities
import CurrenciesApi
import TestSupport
@testable import Currencies

@MainActor
final class CurrenciesViewModelTests: XCTestCase {
    private var domain: TestCurrenciesDeps!
    private var deps: TestCurrenciesViewModelDeps!
    /// Stands in for the screen's `.task`.
    private var observation: Task<Void, Never>?

    override func setUp() async throws {
        try await super.setUp()
        domain = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: "RSD")
        domain.preferences.seedPinsIfNeeded(["RSD", "EUR", "USD"])
        deps = TestCurrenciesViewModelDeps(domain: domain)
    }

    override func tearDown() async throws {
        observation?.cancel()
        observation = nil
        deps = nil
        domain = nil
        try await super.tearDown()
    }

    func testPickerShowsPinnedOnlyInPinnedSection() async {
        let sut = await loadedViewModel(mode: .picker(.accountCurrency(selectedCurrencyId: "EUR")))

        XCTAssertEqual(sut.pinnedCurrencies.map(\.id), ["RSD", "EUR", "USD"])
        XCTAssertEqual(Set(sut.otherCurrencies.map(\.id)), ["CHF", "DZD"])
    }

    func testAccountPickerChecksTheAccountCurrencyNotTheDefault() async {
        let sut = await loadedViewModel(mode: .picker(.accountCurrency(selectedCurrencyId: "eur")))

        XCTAssertEqual(sut.selectedCurrencyId, "EUR")
        XCTAssertEqual(sut.title, Strings.Currencies.pickerTitle)
    }

    func testDefaultPickerChecksTheDefault() async {
        let sut = await loadedViewModel(mode: .picker(.defaultCurrency))

        XCTAssertEqual(sut.selectedCurrencyId, "RSD")
        XCTAssertEqual(sut.title, Strings.Currencies.defaultCurrency)
    }

    func testManageModeShowsDefaultInItsOwnSection() async {
        let sut = await loadedViewModel(mode: .manage)

        XCTAssertEqual(sut.defaultCurrency?.id, "RSD")
        XCTAssertEqual(sut.pinnedCurrencies.map(\.id), ["EUR", "USD"])
        XCTAssertNil(sut.selectedCurrencyId)
    }

    func testTogglePinMovesCurrencyBetweenSections() async {
        let sut = await loadedViewModel(mode: .picker(.defaultCurrency))

        sut.togglePin(TestCurrencies.chf)
        await settle()

        XCTAssertTrue(sut.pinnedCurrencies.map(\.id).contains("CHF"))
        XCTAssertFalse(sut.otherCurrencies.map(\.id).contains("CHF"))
    }

    func testDefaultCannotBeUnpinned() async {
        let sut = await loadedViewModel(mode: .picker(.defaultCurrency))

        XCTAssertFalse(sut.canTogglePin(TestCurrencies.rsd))
        sut.togglePin(TestCurrencies.rsd)
        await settle()

        XCTAssertEqual(sut.pinnedCurrencies.first?.id, "RSD")
    }

    func testSearchMatchesCountryAndPutsPinnedFirst() async {
        let sut = await loadedViewModel(mode: .picker(.defaultCurrency))

        sut.searchQuery = "dinar"
        XCTAssertEqual(sut.searchResults.map(\.id), ["RSD", "DZD"])

        sut.searchQuery = "switzerland"
        XCTAssertEqual(sut.searchResults.map(\.id), ["CHF"])
    }

    func testPinnedSubtitleExplainsWhyItIsPinned() async {
        deps.getAccounts.accounts = [
            Account.test(id: "a1", name: "Revolut", currencyCode: "EUR", balance: 10),
            Account.test(id: "a2", name: "Savings", currencyCode: "EUR", balance: 20)
        ]
        let sut = await loadedViewModel(mode: .picker(.defaultCurrency))
        await sut.reloadAccounts()

        XCTAssertEqual(sut.subtitle(for: TestCurrencies.eur, in: .pinned), "EUR · \(Strings.Currencies.accountsCount(2))")
        XCTAssertEqual(sut.subtitle(for: TestCurrencies.rsd, in: .pinned), "RSD · \(Strings.Currencies.defaultLabel)")
        XCTAssertEqual(sut.subtitle(for: TestCurrencies.chf, in: .all), "CHF · Switzerland")
    }

    func testFailedReloadKeepsTheAccountCounts() async {
        deps.getAccounts.accounts = [Account.test(id: "a1", currencyCode: "EUR")]
        let sut = await loadedViewModel(mode: .manage)
        await sut.reloadAccounts()

        deps.getAccounts.error = URLError(.unknown)
        await sut.reloadAccounts()

        XCTAssertEqual(sut.accountCounts, ["EUR": 1])
    }

    func testCancelledFirstLoadShowsNoErrorAndRunsAgain() async {
        domain.store.getCurrenciesError = CancellationError()
        domain.store.storedCurrencies = []
        let sut = await loadedViewModel(mode: .manage)
        XCTAssertEqual(sut.state, .loading, "Leaving the screen isn't a failed load")
        await waitUntil { self.domain.store.getCurrenciesCallCount >= 1 }
        let loads = domain.store.getCurrenciesCallCount

        domain.store.getCurrenciesError = nil
        appear(sut) // The list reappears.

        await waitUntil { sut.state == .loaded([]) }
        XCTAssertEqual(domain.store.getCurrenciesCallCount, loads + 1)
    }

    func testPinsChangedWhileTheListWasCoveredArriveOnReturn() async {
        let sut = await loadedViewModel(mode: .manage)
        observation?.cancel()
        await observation?.value // The streams ended with it.

        domain.preferences.setPinned(true, currencyId: "CHF")
        XCTAssertFalse(sut.pinnedCurrencies.map(\.id).contains("CHF"), "Nothing is followed while the list is covered")

        appear(sut)

        await waitUntil { sut.pinnedCurrencies.map(\.id) == ["EUR", "USD", "CHF"] }
    }

    func testManageSubtitleShowsReadableRate() async {
        let sut = await loadedViewModel(mode: .manage)
        let missing = Currency(id: "XYZ", name: "X", symbol: "X", country: "X", exchangeRate: 0)

        XCTAssertTrue(sut.subtitle(for: TestCurrencies.eur, in: .pinned).hasSuffix("RSD"))
        XCTAssertEqual(sut.subtitle(for: missing, in: .all), Strings.Currencies.noRate)
    }
}

// MARK: - Private Methods

private extension CurrenciesViewModelTests {
    func loadedViewModel(mode: CurrenciesListMode) async -> CurrenciesViewModel {
        let sut = CurrenciesViewModel(deps: deps, mode: mode)
        appear(sut)
        await settle()
        return sut
    }

    /// Follows the data as the screen does while it's shown.
    func appear(_ sut: CurrenciesViewModel) {
        observation?.cancel()
        observation = Task { await sut.observe() }
    }

    /// Lets the load task and the streams deliver.
    func settle() async {
        for _ in 0..<5 {
            await Task.yield()
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }
}
