import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import Currencies
import CurrenciesApi
import FactoryKit
import Foundation
import StorageApi
import Transactions
import TransactionsApi
import UIKit
import VoiceInput
import WalletPayments
import WalletPaymentsApi

private struct ContainerWalletPaymentDraftBuilderDeps: WalletPaymentDraftBuilderDeps {
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getDefaultAccountUseCase: GetDefaultAccountUseCase { Container.shared.getDefaultAccountUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var walletCardStore: any WalletCardStoring { Container.shared.walletCardStore() }
    var merchantCategoryRepository: MerchantCategoryRepository { Container.shared.merchantCategoryRepository() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var defaultCurrencyCode: String? { Container.shared.userDefaultsStorage().rawDefaultCurrencyId }
}

@MainActor
private struct ContainerWalletPaymentsViewsFactoryDeps: WalletPaymentsViewsFactoryImplDeps {
    var applePaySetupStore: any ApplePaySetupStoring { Container.shared.applePaySetupStore() }
    var walletCardStore: any WalletCardStoring { Container.shared.walletCardStore() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var notificationAuthorization: any NotificationAuthorizing { Container.shared.notificationAuthorization() }
    var shortcutLink: URL? { ApplePayShortcutLink.url(in: .main) }
    var notificationSettingsURL: URL? { URL(string: UIApplication.openNotificationSettingsURLString) }
    var merchantCategoryRepository: MerchantCategoryRepository { Container.shared.merchantCategoryRepository() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

@MainActor
private struct ContainerWalletPaymentRunnerDeps: WalletPaymentRunnerDeps {
    var walletPaymentDraftBuilder: WalletPaymentDraftBuilder {
        WalletPaymentDraftBuilder(deps: ContainerWalletPaymentDraftBuilderDeps())
    }
    var saveDraftUseCase: SaveDraftUseCase { Container.shared.saveDraftUseCase() }
    var walletPaymentNotifier: any WalletPaymentNotifying { Container.shared.walletPaymentNotifier() }
    var applePaySetupStore: any ApplePaySetupStoring { Container.shared.applePaySetupStore() }
    var backgroundTaskExtender: any BackgroundTaskExtending { Container.shared.backgroundTaskExtender() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

extension Container {
    /// Payment notifications. Registered here: they share VoiceInput's notification permission, so
    /// "notifications off" is decided in one place. UI tests get a silent one.
    var walletPaymentNotifier: Factory<any WalletPaymentNotifying> {
        self {
            MainActor.assumeIsolated {
                if CommandLine.arguments.contains(AppLaunchArguments.uiTesting) {
                    return SilentWalletPaymentNotifier()
                }
                return WalletPaymentNotifier(
                    authorization: self.notificationAuthorization(),
                    center: UserNotificationPaymentPoster()
                )
            }
        }
    }

    /// Settings › Apple Pay. Registered here: it needs Accounts and VoiceInput's notification
    /// permission next to WalletPayments.
    var walletPaymentsViewsFactory: Factory<WalletPaymentsViewsFactory> {
        self { MainActor.assumeIsolated { WalletPaymentsViewsFactoryImpl(deps: ContainerWalletPaymentsViewsFactoryDeps()) } }
            .shared
    }

    /// Runs one Apple Pay payment; used by the app's `LogWalletPaymentIntent`. Registered here: it
    /// needs Accounts, Currencies and Transactions next to WalletPayments.
    var walletPaymentRunner: Factory<WalletPaymentRunner> {
        self { MainActor.assumeIsolated { WalletPaymentRunner(deps: ContainerWalletPaymentRunnerDeps()) } }
    }
}
