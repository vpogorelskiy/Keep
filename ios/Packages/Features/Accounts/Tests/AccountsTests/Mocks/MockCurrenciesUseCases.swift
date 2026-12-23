import AccountsApi
import Analytics
import CoreUtilities
import CurrenciesApi
import Foundation
import Icons
import TestSupport
@testable import Accounts

final class MockObserveCurrenciesUseCase: ObserveCurrenciesUseCase, @unchecked Sendable {
    let stream = AsyncStreamStub<[Currency]>([])

    func execute() -> AsyncStream<[Currency]> {
        stream.makeStream()
    }

    func send(_ currencies: [Currency]) {
        stream.send(currencies)
    }
}

final class MockGetCurrenciesUseCase: GetCurrenciesUseCase, @unchecked Sendable {
    var currencies: [Currency] = []
    var error: Error?
    /// While set, `execute()` waits for it, so a test can look at the state before the rates load.
    var gate: AsyncStream<Void>?
    private(set) var executeCount = 0

    func execute() async throws -> [Currency] {
        executeCount += 1
        if let gate {
            for await _ in gate { break }
        }
        if let error { throw error }
        return currencies
    }
}

final class MockAnalyticsService: AnalyticsService, @unchecked Sendable {
    private(set) var events: [AnalyticsEvent] = []
    private(set) var recordedErrors: [Error] = []

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        recordedErrors.append(error)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}

struct MockAccountsViewModelDeps: AccountsViewModelDeps {
    let observeAccountsUseCase: ObserveAccountsUseCase
    let deleteAccountUseCase: DeleteAccountUseCase
    let userDefaultsStorage: UserDefaultsStorageProtocol
    let observeCurrenciesUseCase: ObserveCurrenciesUseCase
    let getCurrenciesUseCase: GetCurrenciesUseCase
    let analytics: any AnalyticsService
}

struct MockAddAccountViewModelDeps: AddAccountViewModelDeps {
    let createAccountUseCase: CreateAccountUseCase
    let getAccountUseCase: GetAccountUseCase
    let getAccountsUseCase: GetAccountsUseCase
    let deleteAccountUseCase: DeleteAccountUseCase
    let recordIconUsageUseCase: RecordIconUsageUseCase
    let userDefaultsStorage: UserDefaultsStorageProtocol
    let analytics: any AnalyticsService
}
