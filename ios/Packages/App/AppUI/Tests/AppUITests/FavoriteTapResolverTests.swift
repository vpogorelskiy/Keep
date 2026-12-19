import Analytics
import CoreDomain
import FavoritesApi
import XCTest
@testable import AppUI

/// Tapping a favorite: the prefill, or nil for the "couldn't open" toast; a read failure is
/// tracked, a favorite deleted meanwhile isn't.
final class FavoriteTapResolverTests: XCTestCase {
    func testFoundFavoriteGivesItsPrefill() async {
        let coffee = Favorite(id: "coffee", amount: 5, accountId: "cash", description: "Coffee")
        let deps = ResolverDeps(result: .success([coffee]))

        let prefill = await FavoriteTapResolver(deps: deps).prefill(favoriteId: "coffee")

        XCTAssertEqual(prefill, AddTransactionPrefill(favorite: coffee))
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testMissingFavoriteGivesNilWithoutTrackingAnError() async {
        let deps = ResolverDeps(result: .success([]))

        let prefill = await FavoriteTapResolver(deps: deps).prefill(favoriteId: "gone")

        XCTAssertNil(prefill)
        XCTAssertTrue(deps.recorder.errors.isEmpty, "a favorite deleted meanwhile is a normal race")
    }

    func testReadFailureGivesNilAndIsTracked() async {
        let deps = ResolverDeps(result: .failure(NSError(domain: "store", code: 1)))

        let prefill = await FavoriteTapResolver(deps: deps).prefill(favoriteId: "coffee")

        XCTAssertNil(prefill)
        XCTAssertEqual(deps.recorder.errors.count, 1)
        XCTAssertEqual(deps.recorder.metadata.first?["entity_type"], "favorite")
        XCTAssertEqual(deps.recorder.metadata.first?["operation"], "read")
    }
}

// MARK: - Mocks

private struct ResolverDeps: FavoriteTapResolverDeps {
    let result: Result<[Favorite], Error>
    let recorder = ErrorRecorder()

    var getFavoritesUseCase: GetFavoritesUseCase { StubGetFavorites(result: result) }
    var analytics: any AnalyticsService { recorder }
}

private struct StubGetFavorites: GetFavoritesUseCase {
    let result: Result<[Favorite], Error>

    func execute() async throws -> [Favorite] {
        try result.get()
    }
}

private final class ErrorRecorder: AnalyticsService, @unchecked Sendable {
    private(set) var errors: [Error] = []
    private(set) var metadata: [[String: String]] = []

    func track(_ event: AnalyticsEvent) {}

    func recordError(
        _ error: Error,
        metadata: [String: String]
    ) {
        errors.append(error)
        self.metadata.append(metadata)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}
