import CoreDomain
import Foundation
import TransactionsApi

@MainActor
final class MockGetTransactionsUseCase: GetTransactionsUseCase {
    var transactionsToReturn: [Transaction] = []
    var error: Error?
    /// Account and category names by id: `.text` also matches them, as the store does.
    var namesById: [String: String] = [:]
    /// Calls whose predicates this returns true for wait until `releaseHeldCalls()`, then return
    /// what matched when they were made (a slow, stale read).
    var holdsCall: ([TransactionPredicate]) -> Bool = { _ in false }
    /// Every predicate list passed to `execute(predicates:)`, in order.
    private(set) var predicatesPassed: [[TransactionPredicate]] = []
    /// Calls waiting for `releaseHeldCalls()`.
    private(set) var heldCallCount = 0

    func lastPredicatesContainText(_ query: String) -> Bool {
        predicatesPassed.last?.contains(.text(query)) ?? false
    }

    /// The transactions `predicates` match, in the store's order (`date DESC, id DESC`).
    func matching(_ predicates: [TransactionPredicate]) -> [Transaction] {
        transactionsToReturn
            .filter { transaction in predicates.allSatisfy { matches($0, transaction) } }
            .sorted { lhs, rhs in lhs.date != rhs.date ? lhs.date > rhs.date : lhs.id > rhs.id }
    }

    func releaseHeldCalls() {
        let calls = heldCalls
        heldCalls = []
        heldCallCount = 0
        calls.forEach { $0.resume() }
    }

    nonisolated func execute(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        let (err, found, isHeld) = await MainActor.run {
            predicatesPassed.append(predicates)
            return (error, matching(predicates), holdsCall(predicates))
        }
        if isHeld {
            await hold()
        }
        if let err { throw err }
        return found
    }

    nonisolated func execute(ids: [String]) async throws -> [Transaction] {
        let err = await MainActor.run { error }
        if let err { throw err }
        return await MainActor.run {
            let set = Set(ids)
            return transactionsToReturn.filter { set.contains($0.id) }
        }
    }

    private var heldCalls: [CheckedContinuation<Void, Never>] = []
}

// MARK: - Private Methods

private extension MockGetTransactionsUseCase {
    func matches(_ predicate: TransactionPredicate, _ transaction: Transaction) -> Bool {
        guard case .text(let query) = predicate else { return predicate.matches(transaction) }
        let term = TransactionSearchText.term(query)
        let names = [transaction.fromAccountId, transaction.toAccountId, transaction.categoryId ?? ""].compactMap { namesById[$0] }
        return predicate.matches(transaction) || names.contains { TransactionSearchText.fold($0).contains(term) }
    }

    nonisolated func hold() async {
        await withCheckedContinuation { continuation in
            Task { @MainActor in
                self.heldCalls.append(continuation)
                self.heldCallCount += 1
            }
        }
    }
}
