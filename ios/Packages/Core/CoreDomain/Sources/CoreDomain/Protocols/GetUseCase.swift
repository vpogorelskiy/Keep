/// Generic protocol for fetching entities.
public protocol GetUseCase<T> {
    associatedtype T
    func execute() async throws -> T
}
