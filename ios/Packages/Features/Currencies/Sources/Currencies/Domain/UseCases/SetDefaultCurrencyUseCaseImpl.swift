import CoreUtilities
import CurrenciesApi
import Foundation

public protocol SetDefaultCurrencyUseCaseImplDeps: Sendable {
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
    var refreshCurrencyRatesUseCase: RefreshCurrencyRatesUseCase { get }
}

public final class SetDefaultCurrencyUseCaseImpl: SetDefaultCurrencyUseCase, @unchecked Sendable {
    public typealias Deps = SetDefaultCurrencyUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(currencyId: String) async {
        let code = currencyId.uppercased()
        guard code != deps.userDefaultsStorage.rawDefaultCurrencyId else { return }
        deps.userDefaultsStorage.set(code, forKey: .defaultCurrencyId)
        deps.currencyPreferencesStore.setPinned(true, currencyId: code)
        deps.currencyPreferencesStore.notifyDefaultCurrencyChanged()
        do {
            try await deps.refreshCurrencyRatesUseCase.execute()
        } catch {
            Logger.shared.error("Failed to refresh currency rates for base \(code): \(error.localizedDescription)")
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
}
