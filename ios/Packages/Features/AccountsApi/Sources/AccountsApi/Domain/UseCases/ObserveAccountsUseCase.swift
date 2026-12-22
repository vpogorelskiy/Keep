import CombineCompat
import CoreDomain
import Foundation

/// Publishes the accounts, again whenever they change.
public protocol ObserveAccountsUseCase {
    func execute() -> AnyPublisher<[Account], Never>
}
