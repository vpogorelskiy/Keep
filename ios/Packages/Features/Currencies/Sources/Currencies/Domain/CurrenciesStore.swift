import Assets
import Combine
import CurrenciesApi
import Foundation

private let currenciesFileName = "currencies.json"

public final class CurrenciesStore: CurrenciesStoreProtocol {
    // MARK: - Public Variables

    public var currenciesPublisher: AnyPublisher<[Currency], Never> {
        subject.eraseToAnyPublisher()
    }

    // MARK: - Constructors

    public init(fileManager: FileManager = .default, bundle: Bundle = AssetsBundle.bundle) {
        self.fileManager = fileManager
        self.bundle = bundle
        self.subject = CurrentValueSubject<[Currency], Never>([])
    }

    // MARK: - Public Methods

    public func getCurrencies() async throws -> [Currency] {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [weak self] in
                guard let self else { return continuation.resume(throwing: CurrenciesDataError.decodeFailed) }
                if !self.subject.value.isEmpty {
                    return continuation.resume(returning: self.subject.value)
                }
                if let cached = self.loadFromCaches() {
                    self.subject.send(cached)
                    return continuation.resume(returning: cached)
                }
                do {
                    let bundleCurrencies = try self.loadFromBundle()
                    self.subject.send(bundleCurrencies)
                    continuation.resume(returning: bundleCurrencies)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public func updateCurrencies(_ currencies: [Currency]) throws {
        let url: URL
        guard let cachesDir = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            throw CurrenciesDataError.resourceNotFound
        }
        url = cachesDir.appendingPathComponent(currenciesFileName)

        let data = try JSONEncoder().encode(currencies)
        try data.write(to: url)

        queue.sync { [weak self] in
            self?.subject.send(currencies)
        }
    }

    // MARK: - Private Variables

    private let fileManager: FileManager
    private let bundle: Bundle
    private let subject: CurrentValueSubject<[Currency], Never>
    private let queue = DispatchQueue(label: "CurrenciesStore.sync", qos: .userInitiated)
}

// MARK: - Private Methods
private extension CurrenciesStore {
    func loadFromCaches() -> [Currency]? {
        guard let cachesDir = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let url = cachesDir.appendingPathComponent(currenciesFileName)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode([Currency].self, from: data)
    }

    func loadFromBundle() throws -> [Currency] {
        guard let url = bundle.url(forResource: "currencies", withExtension: "json") else {
            throw CurrenciesDataError.resourceNotFound
        }

        do {
            let data = try Data(contentsOf: url)
            let currencies = try JSONDecoder().decode([Currency].self, from: data)
            return currencies
        } catch {
            throw CurrenciesDataError.decodeFailed
        }
    }
}
