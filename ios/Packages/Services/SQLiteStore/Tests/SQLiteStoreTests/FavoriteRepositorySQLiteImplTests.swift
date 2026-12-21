import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation
@testable import SQLiteStore
import TestSupport
import XCTest

/// Favorites are local-only: they never reach the document.
@MainActor
final class FavoriteRepositorySQLiteImplTests: XCTestCase {
    private var sut: FavoriteRepositorySQLiteImpl!
    private var analytics: RecordingAnalyticsService!

    override func setUp() async throws {
        analytics = RecordingAnalyticsService()
        sut = FavoriteRepositorySQLiteImpl(store: try LocalStore.inMemory(), analytics: analytics)
    }

    func testCreate_roundTrips() async throws {
        let favorite = makeFavorite(id: "f1", order: 0)

        try await sut.createFavorite(favorite)

        let stored = try await sut.getFavorite(id: "f1")
        XCTAssertEqual(stored, favorite)
        XCTAssertEqual(analytics.events, [.entityCreated(.favorite)])
    }

    func testCreate_normalizesTags() async throws {
        var favorite = makeFavorite(id: "f1", order: 0)
        favorite.tags = [" Morning\n", "morning", "Café"]

        try await sut.createFavorite(favorite)

        let stored = try await sut.getFavorite(id: "f1")
        XCTAssertEqual(stored?.tags, ["morning", "café"])
    }

    func testGetFavorite_missing_isNil() async throws {
        let missing = try await sut.getFavorite(id: "nope")
        XCTAssertNil(missing)
    }

    func testPublisher_alreadyHoldsTheValueWhenTheWriteReturns() async throws {
        var latest: [Favorite] = []
        let subscription = sut.favoritesPublisher.sink { latest = $0 }
        defer { subscription.cancel() }

        try await sut.createFavorite(makeFavorite(id: "f1", order: 0))
        XCTAssertEqual(latest.map(\.id), ["f1"])

        try await sut.deleteFavorite(id: "f1")
        XCTAssertTrue(latest.isEmpty)
    }

    func testGetFavorites_sortedByOrder_thenByInsertion() async throws {
        try await sut.createFavorite(makeFavorite(id: "c", order: 2))
        try await sut.createFavorite(makeFavorite(id: "a", order: 0))
        try await sut.createFavorite(makeFavorite(id: "b1", order: 1))
        try await sut.createFavorite(makeFavorite(id: "b2", order: 1))

        let ids = try await sut.getFavorites().map(\.id)

        XCTAssertEqual(ids, ["a", "b1", "b2", "c"])
    }

    func testUpdate_stampsUpdatedAt_andTracks() async throws {
        let original = makeFavorite(id: "f1", order: 0)
        try await sut.createFavorite(original)

        var changed = original
        changed.description = "Lunch"
        try await sut.updateFavorite(changed)

        let stored = try await sut.getFavorite(id: "f1")
        XCTAssertEqual(stored?.description, "Lunch")
        XCTAssertGreaterThan(stored?.updatedAt ?? .distantPast, original.updatedAt)
        XCTAssertEqual(analytics.events, [.entityCreated(.favorite), .entityUpdated(.favorite)])
    }

    func testUpdateFavorites_replacesAllInOneBatch_withoutTracking() async throws {
        try await sut.createFavorite(makeFavorite(id: "a", order: 0))
        try await sut.createFavorite(makeFavorite(id: "b", order: 1))

        try await sut.updateFavorites([makeFavorite(id: "a", order: 1), makeFavorite(id: "b", order: 0)])

        let ids = try await sut.getFavorites().map(\.id)
        XCTAssertEqual(ids, ["b", "a"])
        XCTAssertEqual(analytics.events, [.entityCreated(.favorite), .entityCreated(.favorite)])
    }

    func testUpdateFavorites_empty_isNoOp() async throws {
        try await sut.updateFavorites([])

        let all = try await sut.getFavorites()
        XCTAssertTrue(all.isEmpty)
    }

    func testDelete_removesOneAndTracks() async throws {
        try await sut.createFavorite(makeFavorite(id: "a", order: 0))
        try await sut.createFavorite(makeFavorite(id: "b", order: 1))

        try await sut.deleteFavorite(id: "a")

        let ids = try await sut.getFavorites().map(\.id)
        XCTAssertEqual(ids, ["b"])
        XCTAssertEqual(analytics.events.last, .entityDeleted(.favorite))
    }

    func testDeleteAll_removesEverything_withoutTracking() async throws {
        try await sut.createFavorite(makeFavorite(id: "a", order: 0))
        try await sut.createFavorite(makeFavorite(id: "b", order: 1))
        let tracked = analytics.events.count

        try await sut.deleteAllFavorites()

        let all = try await sut.getFavorites()
        XCTAssertTrue(all.isEmpty)
        XCTAssertEqual(analytics.events.count, tracked)
    }
}

// MARK: - Private Methods

private extension FavoriteRepositorySQLiteImplTests {
    func makeFavorite(
        id: String,
        order: Int
    ) -> Favorite {
        Favorite(
            id: id,
            amount: 5,
            accountId: "card",
            categoryId: "food",
            description: "Coffee",
            tags: ["morning"],
            order: order,
            createdAt: Date(timeIntervalSince1970: 100),
            updatedAt: Date(timeIntervalSince1970: 100)
        )
    }
}
