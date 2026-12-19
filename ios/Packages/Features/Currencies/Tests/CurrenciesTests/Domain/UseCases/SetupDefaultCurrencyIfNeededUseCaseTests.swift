import CoreDomain
import XCTest
import CoreUtilities
import CurrenciesApi
@testable import Currencies

final class SetupDefaultCurrencyIfNeededUseCaseTests: XCTestCase {
    func testFirstLaunchSetsDefaultFromLocaleAndSeedsPins() async throws {
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: nil)
        let sut = SetupDefaultCurrencyIfNeededUseCaseImpl(deps: deps, locale: Locale(identifier: "sr_RS"))

        try await sut.execute()

        XCTAssertEqual(deps.defaults.rawDefaultCurrencyId, "RSD")
        XCTAssertEqual(deps.preferences.pinnedCurrencyIds, ["RSD", "EUR", "USD"])
    }

    func testDeviceCurrencyWithoutARate_LeavesTheDefaultAtUSD() async throws {
        // JPY isn't in the test currency list.
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: nil)
        let sut = SetupDefaultCurrencyIfNeededUseCaseImpl(deps: deps, locale: Locale(identifier: "ja_JP"))

        try await sut.execute()

        XCTAssertNil(deps.defaults.rawDefaultCurrencyId)
        XCTAssertEqual(deps.defaults.defaultCurrencyId, "USD")
    }

    func testExistingInstallGetsPinsSeededFromItsDefault() async throws {
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: "CHF")
        let sut = SetupDefaultCurrencyIfNeededUseCaseImpl(deps: deps, locale: Locale(identifier: "en_US"))

        try await sut.execute()

        XCTAssertEqual(deps.defaults.rawDefaultCurrencyId, "CHF")
        XCTAssertEqual(deps.preferences.pinnedCurrencyIds, ["CHF", "EUR", "USD"])
    }

    func testFailedSetupStoresNothingAndTheNextLaunchStillSeeds() async throws {
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: nil)
        let sut = SetupDefaultCurrencyIfNeededUseCaseImpl(deps: deps, locale: Locale(identifier: "sr_RS"))
        deps.store.getCurrenciesError = CurrenciesDataError.resourceNotFound

        try? await sut.execute()
        XCTAssertNil(deps.defaults.rawDefaultCurrencyId)
        XCTAssertFalse(deps.defaults.currencyPinsSeeded)

        // Accounts auto-pin between the failed launch and the next one.
        deps.preferences.pinAccountCurrencies([Account.test(id: "a1", currencyCode: "CHF")])
        deps.store.getCurrenciesError = nil
        try await sut.execute()

        XCTAssertEqual(deps.preferences.pinnedCurrencyIds, ["RSD", "EUR", "USD", "CHF"])
    }

    func testDoesNothingWhenAlreadySetUp() async throws {
        let deps = TestCurrenciesDeps(currencies: TestCurrencies.all, defaultCurrencyId: "USD")
        deps.preferences.seedPinsIfNeeded(["USD"])
        deps.store.getCurrenciesError = CurrenciesDataError.resourceNotFound
        let sut = SetupDefaultCurrencyIfNeededUseCaseImpl(deps: deps, locale: Locale(identifier: "sr_RS"))

        try await sut.execute()

        XCTAssertEqual(deps.preferences.pinnedCurrencyIds, ["USD"])
    }
}
