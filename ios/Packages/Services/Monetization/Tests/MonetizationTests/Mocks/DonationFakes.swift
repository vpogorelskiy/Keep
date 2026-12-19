import Analytics
import CoreUtilities
import Foundation
import MonetizationApi
@testable import Monetization

/// The four donation options at the `Products.storekit` prices, in euros.
enum DonationFixtures {
    static let style = Decimal.FormatStyle.Currency(code: "EUR", locale: Locale(identifier: "en_IE"))
    static let options: [DonationOption] = [
        option(.one, 0.99), option(.ten, 9.99), option(.twentyFive, 24.99)
    ]

    static func option(
        _ id: DonationProductId,
        _ price: Decimal
    ) -> DonationOption {
        DonationOption(id: id, displayPrice: price.formatted(style), price: price, priceFormatStyle: style)
    }
}

@MainActor
final class FakeDonationService: DonationService {
    var isAvailable = true
    var hasDonated = false
    var loadResult: Result<[DonationOption], Error> = .success(DonationFixtures.options)
    var purchaseResult: DonationResult = .purchased
    /// When set, a purchase waits until `release()`.
    var holdsPurchase = false
    private(set) var loadCount = 0
    private(set) var purchases: [(id: DonationProductId, quantity: Int)] = []
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func start() {}

    func loadOptions() async throws -> [DonationOption] {
        loadCount += 1
        return try loadResult.get()
    }

    func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async -> DonationResult {
        purchases.append((id, quantity))
        if holdsPurchase {
            await withCheckedContinuation { waiters.append($0) }
        }
        return purchaseResult
    }

    func release() {
        holdsPurchase = false
        waiters.forEach { $0.resume() }
        waiters = []
    }
}

@MainActor
final class FakeDonationStore: DonationStore {
    var options: [DonationOption] = DonationFixtures.options
    var loadError: Error?
    var purchaseResult: DonationStorePurchase = .verified
    var purchaseError: Error?
    private(set) var purchases: [(id: DonationProductId, quantity: Int)] = []
    private var continuation: AsyncStream<Bool>.Continuation?

    func loadOptions(for ids: [DonationProductId]) async throws -> [DonationOption] {
        if let loadError { throw loadError }
        return options.filter { ids.contains($0.id) }
    }

    func purchase(
        _ id: DonationProductId,
        quantity: Int
    ) async throws -> DonationStorePurchase {
        purchases.append((id, quantity))
        if let purchaseError { throw purchaseError }
        return purchaseResult
    }

    func donationTransactions() -> AsyncStream<Bool> {
        let (stream, continuation) = AsyncStream.makeStream(of: Bool.self)
        self.continuation = continuation
        return stream
    }

    /// A donation transaction arriving outside a purchase (Ask to Buy approved, unfinished at launch).
    func deliver(verified: Bool) {
        continuation?.yield(verified)
    }
}

/// `AnalyticsService` is `Sendable` with synchronous methods, so the recorded events are guarded by a
/// lock instead of an actor.
final class RecordingAnalytics: AnalyticsService, @unchecked Sendable {
    var events: [AnalyticsEvent] { lock.withLock { recorded } }
    var errorCount: Int { lock.withLock { errors } }
    private var recorded: [AnalyticsEvent] = []
    private var errors = 0
    private let lock = NSLock()

    func track(_ event: AnalyticsEvent) {
        lock.withLock { recorded.append(event) }
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        lock.withLock { errors += 1 }
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}

/// `UserDefaultsStorageProtocol` over a dictionary.
final class InMemoryUserDefaults: UserDefaultsStorageProtocol, @unchecked Sendable {
    private var storage: [String: Any] = [:]
    private let lock = NSLock()

    func value<T>(forKey key: String) -> T? {
        lock.withLock { storage[key] as? T }
    }

    func set<T>(_ value: T?, forKey key: String) {
        lock.withLock { storage[key] = value }
    }

    func remove(forKey key: String) {
        lock.withLock { storage[key] = nil }
    }
}
