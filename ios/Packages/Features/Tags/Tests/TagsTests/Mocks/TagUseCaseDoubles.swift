import Combine
import CoreDomain
import Foundation
import TagsApi

final class StubObserveTagsUseCase: ObserveTagsUseCase, @unchecked Sendable {
    // MARK: - Public Variables

    let subject = CurrentValueSubject<[TagUsage], Never>([])

    // MARK: - Public Methods

    func execute() -> AnyPublisher<[TagUsage], Never> {
        subject.eraseToAnyPublisher()
    }
}

final class SpyCreateTagUseCase: CreateTagUseCase, @unchecked Sendable {
    // MARK: - Public Variables

    var error: Error?
    private(set) var created: [String] = []

    // MARK: - Public Methods

    func execute(name: String) async throws {
        if let error { throw error }
        created.append(name)
    }
}

final class SpyRenameTagUseCase: RenameTagUseCase, @unchecked Sendable {
    // MARK: - Public Variables

    var error: Error?
    private(set) var renamed: [(tag: String, newName: String)] = []

    // MARK: - Public Methods

    func execute(
        tag: String,
        to newName: String
    ) async throws {
        if let error { throw error }
        renamed.append((tag, newName))
    }
}

final class SpyDeleteTagUseCase: DeleteTagUseCase, @unchecked Sendable {
    // MARK: - Public Variables

    var error: Error?
    private(set) var deleted: [String] = []

    // MARK: - Public Methods

    func execute(tag: String) async throws {
        if let error { throw error }
        deleted.append(tag)
    }
}

struct StubGetRecentTagsUseCase: GetRecentTagsUseCase {
    // MARK: - Public Variables

    let tags: [String]

    // MARK: - Public Methods

    func execute() -> [String] {
        tags
    }
}
