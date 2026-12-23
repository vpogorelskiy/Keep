import CurrenciesApi
import TestSupport
import XCTest
@testable import Currencies

@MainActor
final class ObserveCurrenciesUseCaseTests: XCTestCase {
    func testExecuteStartsWithTheStoreCurrencies() async {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.eur])
        let recorder = StreamRecorder(ObserveCurrenciesUseCaseImpl(deps: deps).execute())
        defer { recorder.stop() }

        await waitUntil { recorder.values.first?.map(\.id) == ["EUR"] }
    }

    func testCustomRateChangeSendsTheListWithTheRateApplied() async {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.usd, TestCurrencies.eur], defaultCurrencyId: "USD")
        let recorder = StreamRecorder(ObserveCurrenciesUseCaseImpl(deps: deps).execute())
        defer { recorder.stop() }
        await waitUntil { recorder.values.count == 1 }

        deps.preferences.setCustomRate(2, currencyId: "EUR", baseCode: "USD")

        await waitUntil { recorder.values.count == 2 }
        XCTAssertEqual(recorder.values.last?.first { $0.id == "EUR" }?.exchangeRate ?? 0, 0.5, accuracy: 1e-9)
    }

    func testStoreChangeKeepsTheCustomRates() async {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.usd], defaultCurrencyId: "USD")
        deps.preferences.setCustomRate(2, currencyId: "EUR", baseCode: "USD")
        let recorder = StreamRecorder(ObserveCurrenciesUseCaseImpl(deps: deps).execute())
        defer { recorder.stop() }
        await waitUntil { recorder.values.count == 1 }

        deps.store.storedCurrencies = [TestCurrencies.usd, TestCurrencies.eur]

        await waitUntil { recorder.values.last?.count == 2 }
        XCTAssertEqual(recorder.values.last?.first { $0.id == "EUR" }?.exchangeRate ?? 0, 0.5, accuracy: 1e-9)
    }
}
