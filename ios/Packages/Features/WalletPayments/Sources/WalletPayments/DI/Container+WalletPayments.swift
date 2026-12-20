import CoreUtilities
import FactoryKit
import Foundation
import WalletPaymentsApi

public extension Container {
    // MARK: - Apple Pay payments

    /// Card name → account, on this device. One instance, so the intent and the settings screen share
    /// its lock.
    var walletCardStore: Factory<any WalletCardStoring> {
        self { WalletCardStore(userDefaults: self.userDefaultsStorage()) }
            .singleton
    }

    /// How far setup got, on this device. One instance, so the screen sees a run of the intent.
    var applePaySetupStore: Factory<any ApplePaySetupStoring> {
        self { ApplePaySetupStore(userDefaults: self.userDefaultsStorage()) }
            .singleton
    }
}
