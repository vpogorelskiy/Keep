import XCTest
import CurrenciesApi
@testable import Currencies

final class CurrenciesStoreTests: XCTestCase {
    var sut: CurrenciesStore!
    var testBundle: Bundle!

    private func clearCurrenciesCache() {
        if let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            try? FileManager.default.removeItem(at: cachesDir.appendingPathComponent("currencies.json"))
        }
    }

    override func setUp() {
        super.setUp()
        clearCurrenciesCache()
        testBundle = Bundle.module
        sut = CurrenciesStore(fileManager: .default, bundle: testBundle)
    }

    override func tearDown() {
        clearCurrenciesCache()
        sut = nil
        testBundle = nil
        super.tearDown()
    }

    func testGetCurrenciesLoadsFromBundleWhenCacheEmpty() async throws {
        let currencies = try await sut.getCurrencies()

        XCTAssertFalse(currencies.isEmpty)
        XCTAssertTrue(currencies.contains { $0.id == "USD" })
        XCTAssertTrue(currencies.contains { $0.id == "EUR" })
    }

    func testGetCurrenciesReturnsCachedAfterUpdate() async throws {
        _ = try await sut.getCurrencies()

        let updated = [
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "USA", exchangeRate: 1.0)
        ]
        try sut.updateCurrencies(updated)

        let result = try await sut.getCurrencies()
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].id, "USD")
        XCTAssertEqual(result[0].name, "US Dollar")
    }

    func testUpdateCurrenciesPublishesNewValue() throws {
        let expectation = expectation(description: "Publisher emits")
        let updated = [
            Currency(id: "GBP", name: "Pound", symbol: "£", country: "UK", exchangeRate: 0.79)
        ]
        var received: [Currency]?

        let cancellable = sut.currenciesPublisher
            .dropFirst()
            .sink { value in
                received = value
                expectation.fulfill()
            }

        try sut.updateCurrencies(updated)

        wait(for: [expectation], timeout: 1.0)
        XCTAssertEqual(received?.count, 1)
        XCTAssertEqual(received?.first?.id, "GBP")
        cancellable.cancel()
    }

    func testPublisherEmitsCurrentValueOnSubscribe() {
        let expectation = expectation(description: "Publisher emits current")
        var received: [Currency]?

        let cancellable = sut.currenciesPublisher
            .first()
            .sink { value in
                received = value
                expectation.fulfill()
            }

        wait(for: [expectation], timeout: 1.0)
        XCTAssertNotNil(received)
        XCTAssertTrue(received?.isEmpty == true)
        cancellable.cancel()
    }
}
