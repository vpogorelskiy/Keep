import Combine
import CurrenciesApi
import Foundation

public protocol ObserveCurrenciesUseCaseImplDeps {
    var currenciesStore: CurrenciesStoreProtocol { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
}

/// Emits currencies with custom rates applied, again whenever rates or custom rates change.
public final class ObserveCurrenciesUseCaseImpl: ObserveCurrenciesUseCase {
    public typealias Deps = ObserveCurrenciesUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[Currency], Never> {
        let preferences = deps.currencyPreferencesStore
        return deps.currenciesStore.currenciesPublisher
            .combineLatest(preferences.customRatesPublisher.prepend(()))
            .map { currencies, _ in preferences.applyingCustomRates(to: currencies) }
            .eraseToAnyPublisher()
    }

    // MARK: - Private Variables

    private let deps: Deps
}
