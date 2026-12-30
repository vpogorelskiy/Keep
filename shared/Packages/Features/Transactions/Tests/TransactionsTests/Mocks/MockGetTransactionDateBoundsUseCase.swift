import CoreDomain
import Foundation
import TransactionsApi

final class MockGetTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase {
    var boundsToReturn: DateInterval?
    var errorToThrow: Error?
    private(set) var predicatesPassed: [[TransactionPredicate]] = []

    func execute(predicates: [TransactionPredicate]) async throws -> DateInterval? {
        predicatesPassed.append(predicates)
        if let errorToThrow { throw errorToThrow }
        return boundsToReturn
    }
}
