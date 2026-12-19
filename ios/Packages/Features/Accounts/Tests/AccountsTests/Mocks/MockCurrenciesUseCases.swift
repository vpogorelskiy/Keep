import Analytics
import Combine
import CurrenciesApi
import Foundation
@testable import Accounts

final class MockObserveCurrenciesUseCase: ObserveCurrenciesUseCase, @unchecked Sendable {
    let subject = CurrentValueSubject<[Currency], Never>([])

    func execute() -> AnyPublisher<[Currency], Never> {
        subject.eraseToAnyPublisher()
    }

    func send(_ currencies: [Currency]) {
        subject.send(currencies)
    }
}

final class MockGetCurrenciesUseCase: GetCurrenciesUseCase, @unchecked Sendable {
    var currencies: [Currency] = []
    var error: Error?
    private(set) var executeCount = 0

    func execute() async throws -> [Currency] {
        executeCount += 1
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
    let observeCurrenciesUseCase: ObserveCurrenciesUseCase
    let getCurrenciesUseCase: GetCurrenciesUseCase
    let analytics: any AnalyticsService
}
