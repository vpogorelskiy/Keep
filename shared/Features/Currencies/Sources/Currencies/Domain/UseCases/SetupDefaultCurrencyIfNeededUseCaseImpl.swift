import CoreUtilities
import CurrenciesApi
import Foundation

// swiftlint:disable:next type_name
public protocol SetupDefaultCurrencyIfNeededUseCaseImplDeps {
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
}

/// First-launch currency setup: the default currency from the device locale, then the first-launch
/// pins (local currency, EUR, USD and regional extras). Each step runs once; an existing install
/// that predates pinning gets its pins seeded from its current default.
public final class SetupDefaultCurrencyIfNeededUseCaseImpl: SetupDefaultCurrencyIfNeededUseCase {
    public typealias Deps = SetupDefaultCurrencyIfNeededUseCaseImplDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        locale: Locale = .current
    ) {
        self.deps = deps
        self.locale = locale
    }

    // MARK: - Public Methods

    public func execute() async throws {
        let needsDefault = deps.userDefaultsStorage.rawDefaultCurrencyId == nil
        let needsPins = !deps.userDefaultsStorage.currencyPinsSeeded
        guard needsDefault || needsPins else { return }

        let currencies = try await deps.getCurrenciesUseCase.execute()

        if needsDefault, let match = findByLocale(in: currencies) {
            deps.userDefaultsStorage.set(match.id.uppercased(), forKey: .defaultCurrencyId)
        }
        if needsPins {
            let pins = DefaultPinnedCurrencies.currencyIds(
                localCurrencyId: deps.userDefaultsStorage.defaultCurrencyId,
                regionCode: locale.region?.identifier,
                availableIds: Set(currencies.map { $0.id.uppercased() })
            )
            deps.currencyPreferencesStore.seedPinsIfNeeded(pins)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let locale: Locale
}

// MARK: - Private Methods

private extension SetupDefaultCurrencyIfNeededUseCaseImpl {
    func findByLocale(in currencies: [Currency]) -> Currency? {
        let currencyCode = locale.currency?.identifier
            ?? regionDerivedCurrencyCode()
        guard let code = currencyCode else { return nil }
        return currencies.first { $0.id.uppercased() == code.uppercased() }
    }

    func regionDerivedCurrencyCode() -> String? {
        guard let regionCode = locale.region?.identifier else { return nil }
        let localeId = NSLocale.localeIdentifier(fromComponents: [NSLocale.Key.countryCode.rawValue: regionCode])
        return Locale(identifier: localeId).currency?.identifier
    }
}
