import AccountsApi
import CoreDomain
import TestSupport
import XCTest
@testable import Currencies

/// Accounts pin their currencies from launch on (decision 0029), also those arriving through sync.
@MainActor
final class PinAccountCurrenciesUseCaseTests: XCTestCase {
    private var deps: PinDeps!
    private var sut: PinAccountCurrenciesUseCaseImpl!

    override func setUp() async throws {
        try await super.setUp()
        deps = PinDeps()
        sut = PinAccountCurrenciesUseCaseImpl(deps: deps)
    }

    override func tearDown() async throws {
        sut = nil
        deps = nil
        try await super.tearDown()
    }

    func testDoesNothingBeforeStart() {
        deps.observe.stream.send([.test(id: "a1", currencyCode: "EUR")])

        XCTAssertFalse(deps.pinnedIds.contains("EUR"))
    }

    func testPinsTheCurrenciesOfAllAccounts() async {
        sut.start()

        deps.observe.stream.send([.test(id: "a1", currencyCode: "EUR"), .test(id: "a2", currencyCode: "CHF")])

        await waitUntil { self.deps.pinnedIds.contains("EUR") && self.deps.pinnedIds.contains("CHF") }
    }

    func testPinsAccountsThatArriveLater() async {
        sut.start()
        deps.observe.stream.send([.test(id: "a1", currencyCode: "EUR")])
        await waitUntil { self.deps.pinnedIds.contains("EUR") }

        deps.observe.stream.send([.test(id: "a1", currencyCode: "EUR"), .test(id: "a2", currencyCode: "RSD")])

        await waitUntil { self.deps.pinnedIds.contains("RSD") }
    }

    func testStartingTwiceSubscribesOnce() {
        sut.start()
        sut.start()

        XCTAssertEqual(deps.observe.executeCount, 1)
    }
}

@MainActor
private final class PinDeps: PinAccountCurrenciesUseCaseImplDeps {
    let observe = MockObserveAccountsUseCase()
    let domain = TestCurrenciesDeps()

    var pinnedIds: [String] { domain.preferences.pinnedCurrencyIds }
    var observeAccountsUseCase: ObserveAccountsUseCase { observe }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { domain.preferences }
}
