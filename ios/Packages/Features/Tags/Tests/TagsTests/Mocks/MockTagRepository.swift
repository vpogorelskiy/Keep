import Combine
import CoreDomain
import Foundation

final class MockTagRepository: TagRepository, @unchecked Sendable {
    // MARK: - Public Variables

    var usage: [TagUsage] = []
    var error: Error?
    let usageSubject = PassthroughSubject<[TagUsage], Never>()
    private(set) var renamed: [(name: String, newName: String)] = []
    private(set) var removed: [String] = []
    private(set) var added: [String] = []

    var tagUsagePublisher: AnyPublisher<[TagUsage], Never> {
        usageSubject.eraseToAnyPublisher()
    }

    // MARK: - Public Methods

    func getAllTags() async throws -> [String] {
        try await tagUsage().map(\.name)
    }

    func addTag(_ name: String) async throws {
        if let error { throw error }
        added.append(name)
    }

    func saveAll(_ tags: [String]) async throws {}

    func deleteTag(_ name: String) async throws {}

    func tagUsage() async throws -> [TagUsage] {
        if let error { throw error }
        return usage
    }

    func renameTag(_ name: String, to newName: String) async throws {
        if let error { throw error }
        renamed.append((name, newName))
    }

    func removeTag(_ name: String) async throws {
        if let error { throw error }
        removed.append(name)
    }
}
