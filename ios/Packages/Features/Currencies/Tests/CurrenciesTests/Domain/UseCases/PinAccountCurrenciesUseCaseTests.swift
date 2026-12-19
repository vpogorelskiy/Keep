import AccountsApi
import CoreDomain
import XCTest
@testable import Currencies

/// Accounts pin their currencies from launch on (decision 0029), also those arriving through sync.
@MainActor
final class PinAccountCurrenciesUseCaseTests: XCTestCase {
    private var deps: PinDeps!
    private var sut: PinAccountCurrenciesUseCaseImpl!

    override func setUp() {
        super.setUp()
        deps = PinDeps()
        sut = PinAccountCurrenciesUseCaseImpl(deps: deps)
    }

    override func tearDown() {
        sut = nil
        deps = nil
        super.tearDown()
    }

    func testDoesNothingBeforeStart() {
        deps.observe.subject.send([.test(id: "a1", currencyCode: "EUR")])

        XCTAssertFalse(deps.pinnedIds.contains("EUR"))
    }

    func testPinsTheCurrenciesOfAllAccounts() {
        sut.start()

        deps.observe.subject.send([.test(id: "a1", currencyCode: "EUR"), .test(id: "a2", currencyCode: "CHF")])

        XCTAssertTrue(deps.pinnedIds.contains("EUR"))
        XCTAssertTrue(deps.pinnedIds.contains("CHF"))
    }

    func testPinsAccountsThatArriveLater() {
        sut.start()
        deps.observe.subject.send([.test(id: "a1", currencyCode: "EUR")])

        deps.observe.subject.send([.test(id: "a1", currencyCode: "EUR"), .test(id: "a2", currencyCode: "RSD")])

        XCTAssertTrue(deps.pinnedIds.contains("RSD"))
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
