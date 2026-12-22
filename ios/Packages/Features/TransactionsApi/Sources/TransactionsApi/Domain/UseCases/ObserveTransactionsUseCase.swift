#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation

/// Observes the stored transactions.
public protocol ObserveTransactionsUseCase {
    /// Returns a publisher of every stored transaction that emits again after each change.
    func execute() -> AnyPublisher<[Transaction], Never>
}
