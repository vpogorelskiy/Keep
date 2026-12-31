import XCTest
import CurrenciesApi
import CoreUtilities
import Foundation
@testable import Currencies

final class RefreshCurrencyRatesIfNeededUseCaseTests: XCTestCase {
    var sut: RefreshCurrencyRatesIfNeededUseCaseImpl!
    var mockStore: MockCurrenciesStore!
    var mockRates: MockGetExchangeRatesUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!

    override func setUp() {
        super.setUp()
        mockStore = MockCurrenciesStore()
        mockRates = MockGetExchangeRatesUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        sut = RefreshCurrencyRatesIfNeededUseCaseImpl(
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

    func testExecuteRefreshesWhenLastUpdatedIsNil() async {
        mockRates.result = ExchangeRates(baseCode: "USD", rates: ["USD": 1.0], nextUpdateUnix: nil)

        await sut.execute()

        XCTAssertEqual(mockStore.storedCurrencies.count, 2)
    }

    func testExecuteSkipsRefreshWhenLastUpdatedIsToday() async {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        mockUserDefaults.set(today, forKey: UserDefaultsKey.currencyRatesLastUpdatedDate.rawValue)
        mockRates.result = ExchangeRates(baseCode: "USD", rates: ["USD": 1.0], nextUpdateUnix: nil)

        await sut.execute()

        XCTAssertTrue(mockStore.storedCurrencies.isEmpty)
    }
}
