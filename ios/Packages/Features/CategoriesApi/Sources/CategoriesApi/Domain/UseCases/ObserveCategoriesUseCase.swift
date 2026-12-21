#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation

/// Publishes the categories, again whenever they change.
public protocol ObserveCategoriesUseCase {
    func execute() -> AnyPublisher<[SpendingCategory], Never>
}
