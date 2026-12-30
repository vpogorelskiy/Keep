import CoreDomain
import Foundation
import TagsApi

final class MockGetRecentTagsUseCase: GetRecentTagsUseCase {
    private let tags: [String]
    init(_ tags: [String] = []) { self.tags = tags }
    func execute() -> [String] { tags }
}

final class MockGetTagsUseCase: GetTagsUseCase {
    private let tags: [String]
    init(_ tags: [String] = []) { self.tags = tags }
    func execute() async throws -> [TagUsage] { tags.map { TagUsage(name: $0, count: 1) } }
}

final class MockRecordTagUsageUseCase: RecordTagUsageUseCase {
    private(set) var recorded: [String] = []
    func execute(tags: [String]) { recorded = tags }
}
