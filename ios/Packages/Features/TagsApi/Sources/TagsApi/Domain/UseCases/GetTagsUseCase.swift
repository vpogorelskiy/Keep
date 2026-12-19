import CoreDomain

/// The tag list: tags of top-level transactions with their counts, plus unused tags of this device.
public protocol GetTagsUseCase {
    func execute() async throws -> [TagUsage]
}
