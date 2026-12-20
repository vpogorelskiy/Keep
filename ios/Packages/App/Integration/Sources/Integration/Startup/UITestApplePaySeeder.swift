import CoreUI
import CoreUtilities
import FactoryKit
import Foundation
import WalletPayments

/// Puts Settings › Apple Pay into a state for UI and screenshot tests (`--ui-apple-pay`), after
/// `UITestLaunchConfigurator` has wiped the stored state. Does nothing in other launches.
public enum UITestApplePaySeeder {
    // MARK: - Public Methods

    @MainActor
    public static func seedIfNeeded() {
        guard CommandLine.arguments.contains(AppLaunchArguments.uiTesting),
              UITestLaunchConfigurator.applePayCase == Constants.connected else { return }
        let now = Date()
        let setup = Container.shared.applePaySetupStore()
        for step in [ApplePaySetupStep.shortcutAdded, .shortcutTested, .automationOpened, .firstPayment] {
            setup.record(step, at: now)
        }
        // Listed by name: DebitMastercard on top, as on the Penpot board.
        let cards = Container.shared.walletCardStore()
        cards.record(cardName: Constants.unassignedCard)
        cards.record(cardName: Constants.assignedCard)
        cards.assign(accountId: Constants.cardAccountId, toCard: Constants.assignedCard)
        Logger.shared.info("[UITestApplePaySeeder] Seeded the connected state")
    }

    // MARK: - Constants

    private enum Constants {
        static let connected = "connected"
        static let assignedCard = "DebitMastercard"
        static let unassignedCard = "Visa Debit for Priv Individuals"
        /// "Everyday Card" in `apple-pay.fixture.json`.
        static let cardAccountId = "fixture-applepay-card"
    }
}
