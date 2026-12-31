import CurrenciesApi
import Foundation
import TestSupport
import XCTest
@testable import Currencies

final class CurrenciesStoreTests: XCTestCase {
    var sut: CurrenciesStore!
    var testBundle: Foundation.Bundle!

    override func setUp() {
        super.setUp()
        clearCurrenciesCache()
        testBundle = Foundation.Bundle.module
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
        try skipWithoutCachesFolder()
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

    @MainActor
    func testUpdatesStartWithTheCurrentListThenSendChanges() async throws {
        try skipWithoutCachesFolder()
        let recorder = StreamRecorder(sut.currenciesUpdates())
        defer { recorder.stop() }
        await waitUntil { recorder.values == [[]] }

        try sut.updateCurrencies([
            Currency(id: "GBP", name: "Pound", symbol: "£", country: "UK", exchangeRate: 0.79)
        ])

        await waitUntil { recorder.values.last?.map(\.id) == ["GBP"] }
    }

    @MainActor
    func testFirstLoadReachesTheUpdates() async throws {
        let recorder = StreamRecorder(sut.currenciesUpdates())
        defer { recorder.stop() }

        let currencies = try await sut.getCurrencies()

        await waitUntil { recorder.values.last?.count == currencies.count }
    }
}

// MARK: - Private Methods

private extension CurrenciesStoreTests {
    /// Android's test process has no home folder, so its caches folder (`/.cache`) can't be created. The app has one.
    func skipWithoutCachesFolder() throws {
        #if os(Android)
        throw XCTSkip("No caches folder in the test process")
        #endif
    }

    func clearCurrenciesCache() {
        if let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            try? FileManager.default.removeItem(at: cachesDir.appendingPathComponent("currencies.json"))
        }
    }
}
