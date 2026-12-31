import HelpApi
import WalletPaymentsApi

// Stand-ins for services of features that only iOS has: Apple Pay's Wallet automation and TipKit's tips.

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
