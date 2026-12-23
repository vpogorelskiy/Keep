import CoreDomain
import Foundation

/// Streams the accounts: the current list first, then every change (ADR 0074).
public protocol ObserveAccountsUseCase {
    func execute() -> AsyncStream<[Account]>
}
