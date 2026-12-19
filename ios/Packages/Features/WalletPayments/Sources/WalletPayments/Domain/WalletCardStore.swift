import CoreUtilities
import Foundation
import WalletPaymentsApi

/// `WalletCardStoring` in `UserDefaults`, as JSON under one key.
public final class WalletCardStore: WalletCardStoring, @unchecked Sendable {
    // MARK: - Constructors

    public init(userDefaults: UserDefaultsStorageProtocol) {
        self.userDefaults = userDefaults
    }

    // MARK: - Public Methods

    public func cards() -> [WalletCard] {
        lock.withLock { load() }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public func record(cardName: String) {
        lock.withLock {
            var cards = load()
            guard !cards.contains(where: { $0.name == cardName }) else { return }
            cards.append(WalletCard(name: cardName))
            save(cards)
        }
    }

    public func assign(
        accountId: String?,
        toCard cardName: String
    ) {
        lock.withLock {
            var cards = load()
            guard let index = cards.firstIndex(where: { $0.name == cardName }) else {
                Logger.shared.error("\(Constants.logTag) Can't assign an account to an unknown card")
                return
            }
            cards[index].accountId = accountId
            save(cards)
        }
    }

    public func assignedAccountId(
        forCard cardName: String,
        existingAccountIds: Set<String>
    ) -> String? {
        lock.withLock {
            var cards = load()
            guard let index = cards.firstIndex(where: { $0.name == cardName }),
                  let accountId = cards[index].accountId else { return nil }
            guard existingAccountIds.contains(accountId) else {
                Logger.shared.info("\(Constants.logTag) A card's account \(accountId) is gone; the card follows the default account now")
                cards[index].accountId = nil
                save(cards)
                return nil
            }
            return accountId
        }
    }

    // MARK: - Private Variables

    private let userDefaults: UserDefaultsStorageProtocol
    private let lock = NSLock()

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[WalletCardStore]"
    }
}

// MARK: - Private Methods

private extension WalletCardStore {
    /// The stored cards. Unreadable data (a newer format, corruption) is logged and starts a new
    /// list: these are re-learned from the next payments, and assignments are made again.
    func load() -> [WalletCard] {
        guard let data: Data = userDefaults.value(forKey: .walletPaymentCards) else { return [] }
        do {
            return try JSONDecoder().decode([WalletCard].self, from: data)
        } catch {
            Logger.shared.error("\(Constants.logTag) Stored cards can't be read; starting a new list: \(error)")
            return []
        }
    }

    func save(_ cards: [WalletCard]) {
        do {
            userDefaults.set(try JSONEncoder().encode(cards), forKey: .walletPaymentCards)
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't store the cards: \(error)")
        }
    }
}
