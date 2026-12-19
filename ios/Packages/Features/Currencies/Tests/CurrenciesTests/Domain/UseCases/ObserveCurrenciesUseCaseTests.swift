import XCTest
import Combine
import CurrenciesApi
@testable import Currencies

final class ObserveCurrenciesUseCaseTests: XCTestCase {
    func testExecuteEmitsStoreCurrencies() {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.eur])
        var received: [Currency]?
        let cancellable = ObserveCurrenciesUseCaseImpl(deps: deps).execute()
            .sink { received = $0 }

        XCTAssertEqual(received?.map(\.id), ["EUR"])
        cancellable.cancel()
    }

    func testExecuteReEmitsWhenCustomRateChanges() {
        let deps = TestCurrenciesDeps(currencies: [TestCurrencies.usd, TestCurrencies.eur], defaultCurrencyId: "USD")
        var received: [[Currency]] = []
        let cancellable = ObserveCurrenciesUseCaseImpl(deps: deps).execute()
            .sink { received.append($0) }

        deps.preferences.setCustomRate(2, currencyId: "EUR", baseCode: "USD")

        XCTAssertEqual(received.count, 2)
        XCTAssertEqual(received.last?.first { $0.id == "EUR" }?.exchangeRate ?? 0, 0.5, accuracy: 1e-9)
        cancellable.cancel()
    }
}
