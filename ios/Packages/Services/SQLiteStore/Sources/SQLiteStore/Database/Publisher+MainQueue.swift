#if !canImport(Combine)
import Foundation
import OpenCombine
import OpenCombineDispatch

extension Publisher {
    /// `receive(on:)` with a plain dispatch queue, as Combine has it. OpenCombine's scheduler is `queue.ocombine`.
    func receive(on queue: DispatchQueue) -> Publishers.ReceiveOn<Self, DispatchQueue.OCombine> {
        receive(on: queue.ocombine)
    }
}
#endif
