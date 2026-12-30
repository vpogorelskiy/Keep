import XCTest
import CurrenciesApi
@testable import Currencies

final class GetCurrenciesUseCaseTests: XCTestCase {
    func testExecuteReturnsStoreCurrencies() async throws {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.usd])
        let result = try await GetCurrenciesUseCaseImpl(deps: deps).execute()

        XCTAssertEqual(result.map(\.id), ["USD"])
    }

    func testExecuteThrowsWhenStoreThrows() async {
        let deps = TestCurrenciesDeps()
        deps.store.getCurrenciesError = CurrenciesDataError.resourceNotFound

        do {
            _ = try await GetCurrenciesUseCaseImpl(deps: deps).execute()
            XCTFail("Expected throw")
        } catch {
            XCTAssertEqual(error as? CurrenciesDataError, .resourceNotFound)
        }
    }

    func testExecuteAppliesCustomRateForCurrentDefault() async throws {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.usd, TestCurrencies.eur], defaultCurrencyId: "USD")
        // 1 EUR = 1.25 USD → stored rate 0.8 EUR per USD.
        deps.preferences.setCustomRate(1.25, currencyId: "EUR", baseCode: "USD")

        let result = try await GetCurrenciesUseCaseImpl(deps: deps).execute()

        XCTAssertEqual(result.first { $0.id == "EUR" }?.exchangeRate ?? 0, 0.8, accuracy: 1e-9)
    }

    func testExecuteIgnoresCustomRateForAnotherBase() async throws {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.usd, TestCurrencies.eur], defaultCurrencyId: "USD")
        deps.preferences.setCustomRate(2, currencyId: "EUR", baseCode: "RSD")

        let result = try await GetCurrenciesUseCaseImpl(deps: deps).execute()

        XCTAssertEqual(result.first { $0.id == "EUR" }?.exchangeRate, TestCurrencies.eur.exchangeRate)
    }
}
