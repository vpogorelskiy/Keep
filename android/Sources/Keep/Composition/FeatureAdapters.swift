import Assets
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import HelpApi
import RecurringApi
import WalletPaymentsApi

// Stand-ins for the services of the feature packages that don't build for Android yet. Each one goes when its
// package does, with the screens of that feature (milestone m-8).

/// The bundled currencies, whose rates are all 1.
///
/// TODO(KEEP-146): download the rates as iOS does; until then amounts in other currencies are added up 1:1.
struct AndroidGetCurrenciesUseCase: GetCurrenciesUseCase {
    func execute() async throws -> [Currency] {
        guard let url = AssetsBundle.bundle.url(forResource: "currencies", withExtension: "json") else {
            throw CurrencyListError.resourceNotFound
        }
        return try JSONDecoder().decode([Currency].self, from: Data(contentsOf: url))
    }
}

/// The bundled currencies once: without custom rates they never change.
struct AndroidObserveCurrenciesUseCase: ObserveCurrenciesUseCase {
    func execute() -> AsyncStream<[Currency]> {
        AsyncStream { continuation in
            Task {
                do {
                    continuation.yield(try await AndroidGetCurrenciesUseCase().execute())
                } catch {
                    Logger.shared.error("[Currencies] Can't read the bundled currencies: \(error)")
                    continuation.yield([])
                }
                continuation.finish()
            }
        }
    }
}

/// No recurring rules: Android neither makes nor runs them yet.
struct AndroidGetRecurringRulesUseCase: GetRecurringRulesUseCase {
    func execute() async throws -> RecurringRuleList {
        .empty
    }

    func execute(id: String) async throws -> RecurringRule? {
        nil
    }
}

/// Never called: the form offers no Repeat without the Recurring screens.
struct AndroidSaveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase {
    func execute(
        transaction: Transaction,
        repeat settings: RepeatSettings,
        origin: RepeatOrigin
    ) async throws -> SaveTransactionWithRepeatResult {
        throw RecurringUnavailableError.notOnAndroid
    }
}

/// Generates nothing: there are no rules.
@MainActor
final class AndroidRecurringOccurrences: RecurringOccurrencesRunning {
    func runCompletions() -> AsyncStream<RecurringOccurrencesReport> {
        AsyncStream { $0.finish() }
    }

    func start() {}

    func runNow() async -> RecurringOccurrencesReport {
        RecurringOccurrencesReport()
    }
}

/// No cards: Apple Pay payments never arrive on Android.
final class AndroidWalletCardStore: WalletCardStoring {
    func cards() -> [WalletCard] {
        []
    }

    func record(cardName: String) {}

    func assign(
        accountId: String?,
        toCard cardName: String
    ) {}

    func assignedAccountId(
        forCard cardName: String,
        existingAccountIds: Set<String>
    ) -> String? {
        nil
    }
}

/// Tips are TipKit's, so Android shows none.
@MainActor
final class AndroidFeatureTipEvents: FeatureTipEventReporting {
    func report(_ event: FeatureTipEvent) {}
}

enum CurrencyListError: Error {
    case resourceNotFound
}

enum RecurringUnavailableError: Error {
    case notOnAndroid
}
