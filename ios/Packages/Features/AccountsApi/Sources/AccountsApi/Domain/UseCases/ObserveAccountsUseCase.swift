#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation

/// Publishes the accounts, again whenever they change.
public protocol ObserveAccountsUseCase {
    func execute() -> AnyPublisher<[Account], Never>
}
