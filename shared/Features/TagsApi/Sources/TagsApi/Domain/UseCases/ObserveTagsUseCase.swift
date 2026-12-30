import CoreDomain

/// Follows the tag list that ``GetTagsUseCase`` returns.
public protocol ObserveTagsUseCase {
    /// Streams the current list first, then the new one when transactions (synced ones included) or this
    /// device's unused tags change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled.
    func execute() -> AsyncStream<[TagUsage]>
}
