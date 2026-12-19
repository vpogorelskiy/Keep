import Combine
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation

/// Device-only currency preferences: pinned currencies, the account currencies already considered
/// for auto-pinning, and custom exchange rates. Nothing here syncs to the family.
public protocol CurrencyPreferencesStoreProtocol: AnyObject, Sendable {
    /// Pinned codes: the default currency first, then the rest in pin order.
    var pinnedCurrencyIds: [String] { get }

    /// Emits `pinnedCurrencyIds` now and after every change (including a new default currency).
    var pinnedCurrencyIdsPublisher: AnyPublisher<[String], Never> { get }

    /// Emits whenever custom rates change.
    var customRatesPublisher: AnyPublisher<Void, Never> { get }

    /// Pins or unpins `currencyId`. The default currency can't be unpinned.
    func setPinned(_ isPinned: Bool, currencyId: String)

    /// Adds the first-launch pins once, ahead of any pins made earlier; later calls do nothing.
    func seedPinsIfNeeded(_ currencyIds: [String])

    /// Pins the currencies of account/currency pairs not seen before.
    func pinAccountCurrencies(_ accounts: [Account])

    /// Re-emits the pins, e.g. after the default currency changed.
    func notifyDefaultCurrencyChanged()

    /// Custom rate for `currencyId` against `baseCode`, as units of base per 1 currency.
    func customRate(currencyId: String, baseCode: String) -> Double?

    /// Stores (or with `nil` removes) a custom rate, as units of base per 1 currency.
    func setCustomRate(
        _ rate: Double?,
        currencyId: String,
        baseCode: String
    )

    /// Returns `currencies` with custom rates for the current default currency applied.
    func applyingCustomRates(to currencies: [Currency]) -> [Currency]
}

public final class CurrencyPreferencesStore: CurrencyPreferencesStoreProtocol, @unchecked Sendable {
    // MARK: - Public Variables

    public var pinnedCurrencyIds: [String] {
        lock.withLock { orderedPins() }
    }

    public var pinnedCurrencyIdsPublisher: AnyPublisher<[String], Never> {
        pinsSubject.eraseToAnyPublisher()
    }

    public var customRatesPublisher: AnyPublisher<Void, Never> {
        customRatesSubject.eraseToAnyPublisher()
    }

    // MARK: - Constructors

    public init(userDefaults: UserDefaultsStorageProtocol) {
        self.userDefaults = userDefaults
        self.pinsSubject = CurrentValueSubject([])
        pinsSubject.send(pinnedCurrencyIds)
    }

    // MARK: - Public Methods

    public func setPinned(_ isPinned: Bool, currencyId: String) {
        let code = currencyId.uppercased()
        lock.withLock {
            var pins = userDefaults.pinnedCurrencyIds ?? []
            if isPinned {
                guard !pins.contains(code) else { return }
                pins.append(code)
            } else {
                guard code != userDefaults.defaultCurrencyId else { return }
                pins.removeAll { $0 == code }
            }
            userDefaults.pinnedCurrencyIds = pins
        }
        publishPins()
    }

    public func seedPinsIfNeeded(_ currencyIds: [String]) {
        let seeded: Bool = lock.withLock {
            guard !userDefaults.currencyPinsSeeded else { return false }
            let earlierPins = userDefaults.pinnedCurrencyIds ?? []
            userDefaults.pinnedCurrencyIds = Self.unique(currencyIds.map { $0.uppercased() } + earlierPins)
            userDefaults.currencyPinsSeeded = true
            return true
        }
        if seeded { publishPins() }
    }

    public func pinAccountCurrencies(_ accounts: [Account]) {
        let changed: Bool = lock.withLock {
            var seen = Set(userDefaults.seenAccountCurrencies)
            var pins = userDefaults.pinnedCurrencyIds ?? []
            var changed = false
            for account in accounts where !account.currencyCode.isEmpty {
                let code = account.currencyCode.uppercased()
                let key = "\(account.id)\(Constants.pairSeparator)\(code)"
                guard seen.insert(key).inserted else { continue }
                changed = true
                if !pins.contains(code) { pins.append(code) }
            }
            guard changed else { return false }
            userDefaults.seenAccountCurrencies = seen.sorted()
            userDefaults.pinnedCurrencyIds = pins
            return true
        }
        if changed { publishPins() }
    }

    public func notifyDefaultCurrencyChanged() {
        publishPins()
        customRatesSubject.send()
    }

    public func customRate(currencyId: String, baseCode: String) -> Double? {
        userDefaults.customExchangeRates[Self.rateKey(currencyId: currencyId, baseCode: baseCode)]
    }

    public func setCustomRate(
        _ rate: Double?,
        currencyId: String,
        baseCode: String
    ) {
        lock.withLock {
            var rates = userDefaults.customExchangeRates
            rates[Self.rateKey(currencyId: currencyId, baseCode: baseCode)] = rate.flatMap { $0 > 0 ? $0 : nil }
            userDefaults.customExchangeRates = rates
        }
        customRatesSubject.send()
    }

    public func applyingCustomRates(to currencies: [Currency]) -> [Currency] {
        let baseCode = userDefaults.defaultCurrencyId
        let rates = userDefaults.customExchangeRates
        guard !rates.isEmpty else { return currencies }
        return currencies.map { currency in
            guard currency.id != baseCode,
                  let basePerUnit = rates[Self.rateKey(currencyId: currency.id, baseCode: baseCode)],
                  basePerUnit > 0 else {
                return currency
            }
            return Currency(
                id: currency.id,
                name: currency.name,
                symbol: currency.symbol,
                country: currency.country,
                exchangeRate: 1 / basePerUnit
            )
        }
    }

    // MARK: - Private Variables

    private let userDefaults: UserDefaultsStorageProtocol
    private let pinsSubject: CurrentValueSubject<[String], Never>
    private let customRatesSubject = PassthroughSubject<Void, Never>()
    private let lock = NSLock()

    // MARK: - Constants

    private enum Constants {
        static let pairSeparator = "|"
        static let rateKeySeparator = "/"
    }
}

// MARK: - Private Methods

private extension CurrencyPreferencesStore {
    /// Default first, then stored order. Call with the lock held.
    func orderedPins() -> [String] {
        let defaultId = userDefaults.defaultCurrencyId
        let stored = userDefaults.pinnedCurrencyIds ?? []
        return Self.unique([defaultId] + stored)
    }

    func publishPins() {
        pinsSubject.send(pinnedCurrencyIds)
    }

    static func unique(_ codes: [String]) -> [String] {
        var seen = Set<String>()
        return codes.filter { seen.insert($0).inserted }
    }

    static func rateKey(currencyId: String, baseCode: String) -> String {
        "\(baseCode.uppercased())\(Constants.rateKeySeparator)\(currencyId.uppercased())"
    }
}
