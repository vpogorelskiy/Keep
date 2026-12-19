import Combine
import CoreDomain

/// The tag list as `GetTagsUseCase` returns it, republished when transactions (synced ones included)
/// or this device's unused tags change.
public protocol ObserveTagsUseCase {
    func execute() -> AnyPublisher<[TagUsage], Never>
}
