import Foundation
import WalletPaymentsApi

/// An in-memory `WalletCardStoring`: card name → assigned account id.
final class FakeWalletCardStore: WalletCardStoring, @unchecked Sendable {
    var assignments: [String: String] = [:]

    func cards() -> [WalletCard] {
        assignments.map { WalletCard(name: $0.key, accountId: $0.value) }
    }

    func record(cardName: String) {}

    func assign(
        accountId: String?,
        toCard cardName: String
    ) {
        assignments[cardName] = accountId
    }

    func assignedAccountId(
        forCard cardName: String,
        existingAccountIds: Set<String>
    ) -> String? {
        assignments[cardName].flatMap { existingAccountIds.contains($0) ? $0 : nil }
    }
}
