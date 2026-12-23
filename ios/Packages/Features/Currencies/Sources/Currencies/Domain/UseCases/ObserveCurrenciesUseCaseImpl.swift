import CurrenciesApi
import Foundation

public protocol ObserveCurrenciesUseCaseImplDeps {
    var currenciesStore: CurrenciesStoreProtocol { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
}

/// Streams currencies with custom rates applied, again whenever rates or custom rates change.
public final class ObserveCurrenciesUseCaseImpl: ObserveCurrenciesUseCase {
    public typealias Deps = ObserveCurrenciesUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Both sources are followed from the call on, so no change between it and the first read is missed.
    public func execute() -> AsyncStream<[Currency]> {
        let currenciesUpdates = deps.currenciesStore.currenciesUpdates()
        let customRatesChanges = deps.currencyPreferencesStore.customRatesChanges()
        let (stream, continuation) = AsyncStream.makeStream(of: [Currency].self, bufferingPolicy: .bufferingNewest(1))
        let combiner = CurrencyRatesCombiner(preferences: deps.currencyPreferencesStore, continuation: continuation)
        let reading = Task {
            async let rates: Void = {
                for await _ in customRatesChanges {
                    await combiner.customRatesChanged()
                }
            }()
            for await currencies in currenciesUpdates {
                await combiner.currenciesChanged(currencies)
            }
            await rates
        }
        continuation.onTermination = { _ in reading.cancel() }
        return stream
    }

    // MARK: - Private Variables

    private let deps: Deps
}

/// Keeps the latest currencies and yields them with the custom rates applied.
///
/// An actor, so applying the rates and yielding the result are one step: a list computed with older rates
/// can't be yielded after a newer one.
private actor CurrencyRatesCombiner {
    // MARK: - Constructors

    init(
        preferences: CurrencyPreferencesStoreProtocol,
        continuation: AsyncStream<[Currency]>.Continuation
    ) {
        self.preferences = preferences
        self.continuation = continuation
    }

    // MARK: - Public Methods

    func currenciesChanged(_ currencies: [Currency]) {
        latest = currencies
        yieldLatest()
    }

    func customRatesChanged() {
        yieldLatest()
    }

    // MARK: - Private Variables

    private let preferences: CurrencyPreferencesStoreProtocol
    private let continuation: AsyncStream<[Currency]>.Continuation
    /// Nil until the store's first value; a rates change before that has nothing to apply to.
    private var latest: [Currency]?
}

// MARK: - Private Methods

private extension CurrencyRatesCombiner {
    func yieldLatest() {
        guard let latest else { return }
        continuation.yield(preferences.applyingCustomRates(to: latest))
    }
}
