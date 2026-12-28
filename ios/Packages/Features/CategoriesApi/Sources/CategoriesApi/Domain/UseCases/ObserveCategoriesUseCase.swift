import CoreDomain
import Foundation

/// Streams the categories: the current ones first, then them after every change.
public protocol ObserveCategoriesUseCase {
    func execute() -> AsyncStream<[SpendingCategory]>
}
