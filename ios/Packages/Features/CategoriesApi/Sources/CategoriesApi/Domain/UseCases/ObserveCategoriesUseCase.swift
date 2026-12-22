import CombineCompat
import CoreDomain
import Foundation

/// Publishes the categories, again whenever they change.
public protocol ObserveCategoriesUseCase {
    func execute() -> AnyPublisher<[SpendingCategory], Never>
}
