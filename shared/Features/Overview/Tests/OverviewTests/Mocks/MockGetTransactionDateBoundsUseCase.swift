import CoreDomain
import Foundation
import TransactionsApi

/// Returns `boundsToReturn` (or throws `errorToThrow`) and records the predicates it was asked with.
final class MockGetTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase {
    var boundsToReturn: DateInterval? {
        get { bounds.withValue { $0 } }
        set { bounds.withValue { $0 = newValue } }
    }
    var errorToThrow: Error? {
        get { error.withValue { $0 } }
        set { error.withValue { $0 = newValue } }
    }
    var predicatesPassed: [[TransactionPredicate]] { recordedPredicates.withValue { $0 } }

    private let bounds = Locked<DateInterval?>(nil)
    private let error = Locked<Error?>(nil)
    private let recordedPredicates = Locked<[[TransactionPredicate]]>([])

    func execute(predicates: [TransactionPredicate]) async throws -> DateInterval? {
        recordedPredicates.withValue { $0.append(predicates) }
        if let errorToThrow { throw errorToThrow }
        return boundsToReturn
    }
}
