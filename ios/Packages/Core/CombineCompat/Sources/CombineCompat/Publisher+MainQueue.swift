#if !canImport(Combine)
import Foundation

public extension Publisher {
    /// Delivers values on a dispatch queue, as Combine's `receive(on:)` does.
    ///
    /// OpenCombine's scheduler is `queue.ocombine`; this overload lets a call site pass the queue itself.
    func receive(on queue: DispatchQueue) -> Publishers.ReceiveOn<Self, DispatchQueue.OCombine> {
        receive(on: queue.ocombine)
    }
}
#endif
