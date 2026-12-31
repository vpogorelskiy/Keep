import XCTest
import CurrenciesApi
import CoreUtilities
import Foundation
@testable import Currencies

final class RefreshCurrencyRatesUseCaseTests: XCTestCase {
    var sut: RefreshCurrencyRatesUseCaseImpl!
    var mockStore: MockCurrenciesStore!
    var mockRates: MockGetExchangeRatesUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!

    override func setUp() {
        super.setUp()
        mockStore = MockCurrenciesStore()
        mockRates = MockGetExchangeRatesUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        sut = RefreshCurrencyRatesUseCaseImpl(
            userDefaults: mockUserDefaults,
            getExchangeRatesUseCase: mockRates,
            currenciesStore: mockStore,
            bundle: Foundation.Bundle.module
        )
    }

    override func tearDown() {
        sut = nil
        mockStore = nil
        mockRates = nil
        mockUserDefaults = nil
        super.tearDown()
    }

    func testExecuteUpdatesStoreAndUserDefaults() async throws {
        mockRates.result = ExchangeRates(baseCode: "USD", rates: ["USD": 1.0, "EUR": 0.92], nextUpdateUnix: nil)
        let bundleCurrencies = [
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "USA", exchangeRate: 1.0),
            Currency(id: "EUR", name: "Euro", symbol: "€", country: "Eurozone", exchangeRate: 1.0)
        ]
        mockStore.storedCurrencies = bundleCurrencies

        try await sut.execute()

        XCTAssertEqual(mockStore.storedCurrencies.count, 2)
        XCTAssertEqual(mockStore.storedCurrencies.first { $0.id == "EUR" }?.exchangeRate, 0.92)
        let lastUpdated: Date? = mockUserDefaults.value(forKey: UserDefaultsKey.currencyRatesLastUpdatedDate.rawValue)
        XCTAssertNotNil(lastUpdated)
    }

    func testExecuteStoresZeroWhenServiceHasNoRate() async throws {
        mockRates.result = ExchangeRates(baseCode: "USD", rates: ["USD": 1.0], nextUpdateUnix: nil)

        try await sut.execute()

        let eur = mockStore.storedCurrencies.first { $0.id == "EUR" }
        XCTAssertEqual(eur?.exchangeRate, 0)
        XCTAssertEqual(eur?.hasRate, false)
    }

    func testExecuteThrowsWhenBundleLoadFails() async {
        let bundleWithoutResource = Foundation.Bundle.main
        sut = RefreshCurrencyRatesUseCaseImpl(
            userDefaults: mockUserDefaults,
            getExchangeRatesUseCase: mockRates,
            currenciesStore: mockStore,
            bundle: bundleWithoutResource
        )
        guard bundleWithoutResource.url(forResource: "currencies", withExtension: "json") == nil else {
            return
        }

        do {
            try await sut.execute()
            XCTFail("Expected throw")
        } catch {
            XCTAssertEqual(error as? CurrenciesDataError, .resourceNotFound)
        }
    }

    func testExecuteThrowsWhenRatesUseCaseThrows() async {
        mockRates.error = ExchangeRatesError.networkError("Offline")
        sut = RefreshCurrencyRatesUseCaseImpl(
            userDefaults: mockUserDefaults,
            getExchangeRatesUseCase: mockRates,
            currenciesStore: mockStore,
            bundle: Foundation.Bundle.module
        )

        do {
            try await sut.execute()
            XCTFail("Expected throw")
        } catch {
            XCTAssertNotNil(error)
        }
    }
}
