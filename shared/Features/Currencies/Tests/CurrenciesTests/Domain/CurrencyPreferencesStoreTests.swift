import CoreDomain
import CoreUtilities
import CurrenciesApi
import TestSupport
import XCTest
@testable import Currencies

final class CurrencyPreferencesStoreTests: XCTestCase {
    private var defaults: MockUserDefaultsStorage!
    private var sut: CurrencyPreferencesStore!

    override func setUp() {
        super.setUp()
        defaults = MockUserDefaultsStorage()
        defaults.set("RSD", forKey: UserDefaultsKey.defaultCurrencyId.rawValue)
        sut = CurrencyPreferencesStore(userDefaults: defaults)
    }

    override func tearDown() {
        sut = nil
        defaults = nil
        super.tearDown()
    }

    // MARK: - Pins

    func testDefaultCurrencyIsAlwaysFirst() {
        sut.seedPinsIfNeeded(["EUR", "USD", "RSD"])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR", "USD"])
    }

    func testSeedRunsOnlyOnce() {
        sut.seedPinsIfNeeded(["EUR"])
        sut.seedPinsIfNeeded(["USD"])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR"])
    }

    func testAutoPinBeforeSeedDoesNotCancelSeeding() {
        sut.pinAccountCurrencies([Account.test(id: "a1", currencyCode: "CHF")])

        sut.seedPinsIfNeeded(["EUR", "USD"])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR", "USD", "CHF"])
    }

    func testManualPinBeforeSeedDoesNotCancelSeeding() {
        sut.setPinned(true, currencyId: "CHF")

        sut.seedPinsIfNeeded(["EUR"])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR", "CHF"])
    }

    func testPinAppendsAndUnpinRemoves() {
        sut.seedPinsIfNeeded(["EUR"])

        sut.setPinned(true, currencyId: "chf")
        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR", "CHF"])

        sut.setPinned(false, currencyId: "EUR")
        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "CHF"])
    }

    func testDefaultCurrencyCannotBeUnpinned() {
        sut.seedPinsIfNeeded(["RSD", "EUR"])

        sut.setPinned(false, currencyId: "RSD")

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR"])
    }

    @MainActor
    func testPinsStreamStartsWithTheCurrentPinsThenSendsChanges() async {
        let recorder = StreamRecorder(sut.pinnedCurrencyIdsUpdates())
        defer { recorder.stop() }
        await waitUntil { recorder.values == [["RSD"]] }

        sut.setPinned(true, currencyId: "EUR")

        await waitUntil { recorder.values.last == ["RSD", "EUR"] }
    }

    @MainActor
    func testDefaultCurrencyChangeSendsThePinsAndACustomRatesEvent() async {
        let pins = StreamRecorder(sut.pinnedCurrencyIdsUpdates())
        let rates = StreamRecorder(sut.customRatesChanges())
        defer {
            pins.stop()
            rates.stop()
        }
        defaults.set("USD", forKey: UserDefaultsKey.defaultCurrencyId.rawValue)

        sut.notifyDefaultCurrencyChanged()

        await waitUntil { pins.values.last == ["USD"] && rates.values.count == 1 }
    }

    // MARK: - Auto-pin

    func testNewAccountCurrencyIsPinned() {
        sut.seedPinsIfNeeded([])

        sut.pinAccountCurrencies([Account.test(id: "a1", currencyCode: "eur")])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR"])
    }

    func testManualUnpinSticksForAccountsAlreadySeen() {
        let usage = Account.test(id: "a1", currencyCode: "EUR")
        sut.pinAccountCurrencies([usage])
        sut.setPinned(false, currencyId: "EUR")

        sut.pinAccountCurrencies([usage])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD"])
    }

    func testNewAccountRepinsAfterManualUnpin() {
        sut.pinAccountCurrencies([Account.test(id: "a1", currencyCode: "EUR")])
        sut.setPinned(false, currencyId: "EUR")

        sut.pinAccountCurrencies([
            Account.test(id: "a1", currencyCode: "EUR"),
            Account.test(id: "a2", currencyCode: "EUR")
        ])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR"])
    }

    func testCurrencyChangeOfExistingAccountPins() {
        sut.pinAccountCurrencies([Account.test(id: "a1", currencyCode: "EUR")])

        sut.pinAccountCurrencies([Account.test(id: "a1", currencyCode: "CHF")])

        XCTAssertEqual(sut.pinnedCurrencyIds, ["RSD", "EUR", "CHF"])
    }

    // MARK: - Custom rates

    func testCustomRateIsStoredPerBase() {
        sut.setCustomRate(117.5, currencyId: "EUR", baseCode: "RSD")

        XCTAssertEqual(sut.customRate(currencyId: "EUR", baseCode: "RSD"), 117.5)
        XCTAssertNil(sut.customRate(currencyId: "EUR", baseCode: "USD"))
    }

    func testRemovingCustomRate() {
        sut.setCustomRate(117.5, currencyId: "EUR", baseCode: "RSD")

        sut.setCustomRate(nil, currencyId: "EUR", baseCode: "RSD")

        XCTAssertNil(sut.customRate(currencyId: "EUR", baseCode: "RSD"))
    }

    func testNonPositiveCustomRateRemovesTheStoredOne() {
        sut.setCustomRate(117.5, currencyId: "EUR", baseCode: "RSD")
        sut.setCustomRate(0, currencyId: "EUR", baseCode: "RSD")
        XCTAssertNil(sut.customRate(currencyId: "EUR", baseCode: "RSD"))

        sut.setCustomRate(117.5, currencyId: "EUR", baseCode: "RSD")
        sut.setCustomRate(-1, currencyId: "EUR", baseCode: "RSD")
        XCTAssertNil(sut.customRate(currencyId: "EUR", baseCode: "RSD"))
    }

    func testCustomRateGivesARateToACurrencyWithoutOne() {
        sut.setCustomRate(4, currencyId: "XYZ", baseCode: "RSD")
        let missing = Currency(id: "XYZ", name: "X", symbol: "X", country: "X", exchangeRate: 0)

        let result = sut.applyingCustomRates(to: [missing])

        XCTAssertTrue(result[0].hasRate)
        XCTAssertEqual(result[0].exchangeRate, 0.25, accuracy: 1e-12)
    }

    func testCustomRateForTheDefaultCurrencyItselfIsIgnored() {
        sut.setCustomRate(4, currencyId: "RSD", baseCode: "RSD")
        let rsd = Currency(id: "RSD", name: "Dinar", symbol: "DIN", country: "Serbia", exchangeRate: 1)

        XCTAssertEqual(sut.applyingCustomRates(to: [rsd])[0].exchangeRate, 1)
    }

    func testCustomRateStopsApplyingAfterTheDefaultChanges() {
        sut.setCustomRate(125, currencyId: "EUR", baseCode: "RSD")
        let eur = Currency(id: "EUR", name: "Euro", symbol: "€", country: "Eurozone", exchangeRate: 0.9)

        defaults.set("USD", forKey: UserDefaultsKey.defaultCurrencyId.rawValue)

        XCTAssertEqual(sut.applyingCustomRates(to: [eur])[0].exchangeRate, 0.9)
    }

    func testApplyingCustomRatesInvertsToStoredDirection() {
        sut.setCustomRate(125, currencyId: "EUR", baseCode: "RSD")
        let eur = Currency(id: "EUR", name: "Euro", symbol: "€", country: "Eurozone", exchangeRate: 0.0085)

        let result = sut.applyingCustomRates(to: [eur])

        XCTAssertEqual(result[0].exchangeRate, 0.008, accuracy: 1e-12)
    }
}
