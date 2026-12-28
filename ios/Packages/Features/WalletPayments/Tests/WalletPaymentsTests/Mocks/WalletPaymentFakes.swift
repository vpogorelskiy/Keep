import AccountsApi
import Analytics
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import TransactionsApi
import WalletPaymentsApi
@testable import WalletPayments

struct TestError: Error {}

final class FakeGetAccountsUseCase: GetAccountsUseCase {
    var result: Result<[Account], Error> = .success([])
    /// Awaited by the next call only, to hold a load half-way. It answers with the result as it was
    /// when that call started.
    var gate: (() async -> Void)?

    func execute() async throws -> [Account] {
        let result = result
        if let gate {
            self.gate = nil
            await gate()
        }
        return try result.get()
    }
}

final class FakeGetDefaultAccountUseCase: GetDefaultAccountUseCase {
    var result: Result<Account?, Error> = .success(nil)

    func execute() async throws -> Account? {
        try result.get()
    }
}

final class FakeGetCurrenciesUseCase: GetCurrenciesUseCase, @unchecked Sendable {
    var result: Result<[Currency], Error> = .success([])

    func execute() async throws -> [Currency] {
        try result.get()
    }
}

final class FakeGetCategoriesUseCase: GetCategoriesUseCase {
    var result: Result<[SpendingCategory], Error> = .success([])

    func execute() async throws -> [SpendingCategory] {
        try result.get()
    }
}

final class FakeMerchantCategoryRepository: MerchantCategoryRepository {
    var stored: [MerchantCategory] {
        get { subject.value }
        set { subject.send(newValue) }
    }
    var readError: Error?
    var writeError: Error?
    private(set) var saved: [MerchantCategory] = []
    private(set) var deletedIds: [String] = []
    private let subject = ValueBroadcast<[MerchantCategory]>([])

    func merchantCategoriesUpdates() -> AsyncStream<[MerchantCategory]> { subject.updates() }
    func getMerchantCategories() async throws -> [MerchantCategory] { stored }

    func saveMerchantCategory(_ mapping: MerchantCategory) async throws {
        if let writeError { throw writeError }
        saved.append(mapping)
        stored = stored.filter { $0.id != mapping.id } + [mapping]
    }

    func deleteMerchantCategory(id: String) async throws {
        if let writeError { throw writeError }
        deletedIds.append(id)
        stored.removeAll { $0.id == id }
    }

    func getMerchantCategory(merchant: String) async throws -> MerchantCategory? {
        if let readError { throw readError }
        return stored.first { $0.id == MerchantKey.id(for: merchant) }
    }
}

final class FakeDraftBuilderDeps: WalletPaymentDraftBuilderDeps {
    let accounts = FakeGetAccountsUseCase()
    let defaultAccount = FakeGetDefaultAccountUseCase()
    let currencies = FakeGetCurrenciesUseCase()
    let cards = WalletCardStore(userDefaults: MockUserDefaultsStorage())
    let merchants = FakeMerchantCategoryRepository()
    let categories = FakeGetCategoriesUseCase()
    var defaultCurrencyCode: String?

    var getAccountsUseCase: GetAccountsUseCase { accounts }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { defaultAccount }
    var getCurrenciesUseCase: GetCurrenciesUseCase { currencies }
    var walletCardStore: any WalletCardStoring { cards }
    var merchantCategoryRepository: MerchantCategoryRepository { merchants }
    var getCategoriesUseCase: GetCategoriesUseCase { categories }
}

final class SpyAnalytics: AnalyticsService, @unchecked Sendable {
    private(set) var events: [AnalyticsEvent] = []
    private(set) var errors: [[String: String]] = []

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(
        _ error: Error,
        metadata: [String: String]
    ) {
        errors.append(metadata)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}

final class FakeSaveDraftUseCase: SaveDraftUseCase {
    var error: Error?
    private(set) var saved: [TransactionDraft] = []

    func execute(draft: TransactionDraft) async throws {
        if let error { throw error }
        saved.append(draft)
    }
}

@MainActor
final class SpyWalletPaymentNotifier: WalletPaymentNotifying {
    private(set) var notices: [WalletPaymentNotice] = []

    func postPaymentSaved(_ notice: WalletPaymentNotice) async {
        notices.append(notice)
    }
}

@MainActor
final class CountingBackgroundTasks: BackgroundTaskExtending {
    private(set) var begun = 0
    private(set) var ended = 0

    func begin(name: String) -> () -> Void {
        begun += 1
        return { [weak self] in self?.ended += 1 }
    }
}

@MainActor
final class FakeRunnerDeps: WalletPaymentRunnerDeps {
    let builderDeps = FakeDraftBuilderDeps()
    let save = FakeSaveDraftUseCase()
    let notifier = SpyWalletPaymentNotifier()
    let setup = ApplePaySetupStore(userDefaults: MockUserDefaultsStorage())
    let tasks = CountingBackgroundTasks()
    let spyAnalytics = SpyAnalytics()

    var walletPaymentDraftBuilder: WalletPaymentDraftBuilder {
        WalletPaymentDraftBuilder(deps: builderDeps, locale: Locale(identifier: "en_US"))
    }
    var saveDraftUseCase: SaveDraftUseCase { save }
    var walletPaymentNotifier: any WalletPaymentNotifying { notifier }
    var applePaySetupStore: any ApplePaySetupStoring { setup }
    var backgroundTaskExtender: any BackgroundTaskExtending { tasks }
    var analytics: any AnalyticsService { spyAnalytics }
}

@MainActor
final class FakeNotificationAuthorization: NotificationAuthorizing {
    var current: NotificationPermission = .notDetermined
    /// What the system prompt turns `.notDetermined` / `.quiet` into.
    var answer: NotificationPermission = .allowed
    private(set) var fullRequests = 0

    func permission() async -> NotificationPermission { current }
    func requestQuietPermissionIfNeeded() async {}
    func requestFullPermissionIfNeeded() async {
        fullRequests += 1
        current = answer
    }
}

@MainActor
final class FakeObserveCategoriesUseCase: ObserveCategoriesUseCase {
    let broadcast = ValueBroadcast<[SpendingCategory]>([])

    func execute() -> AsyncStream<[SpendingCategory]> {
        broadcast.updates()
    }

    func send(_ categories: [SpendingCategory]) {
        broadcast.send(categories)
    }
}

@MainActor
final class FakeMerchantCategoriesDeps: MerchantCategoriesViewModelDeps {
    let merchants = FakeMerchantCategoryRepository()
    let categories = FakeObserveCategoriesUseCase()
    let spyAnalytics = SpyAnalytics()

    var merchantCategoryRepository: MerchantCategoryRepository { merchants }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { categories }
    var analytics: any AnalyticsService { spyAnalytics }
}

final class FakeSetupViewModelDeps: ApplePaySetupViewModelDeps {
    let setup = ApplePaySetupStore(userDefaults: MockUserDefaultsStorage())
    let cards = WalletCardStore(userDefaults: MockUserDefaultsStorage())
    let accounts = FakeGetAccountsUseCase()
    let notifications = FakeNotificationAuthorization()
    let spyAnalytics = SpyAnalytics()
    let merchants = FakeMerchantCategoryRepository()
    var shortcutLink: URL? = URL(string: "https://www.icloud.com/shortcuts/test")
    var notificationSettingsURL: URL? = URL(string: "app-settings:notifications")

    var applePaySetupStore: any ApplePaySetupStoring { setup }
    var walletCardStore: any WalletCardStoring { cards }
    var getAccountsUseCase: GetAccountsUseCase { accounts }
    var merchantCategoryRepository: MerchantCategoryRepository { merchants }
    var notificationAuthorization: any NotificationAuthorizing { notifications }
    var analytics: any AnalyticsService { spyAnalytics }
}
