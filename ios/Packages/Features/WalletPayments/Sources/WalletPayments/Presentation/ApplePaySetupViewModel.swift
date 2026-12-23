import AccountsApi
import Analytics
import CombineCompat
import CoreDomain
import CoreUtilities
import Foundation
import WalletPaymentsApi

/// A step of the Set up checklist, in screen order.
public enum ApplePaySetupItem: String, CaseIterable, Sendable {
    case addShortcut
    case testShortcut
    case turnOnAutomation
    case allowNotifications
    case firstPayment
}

/// A card under Cards: its name as Wallet sends it and the account its payments go to.
public struct ApplePayCardRow: Equatable, Identifiable, Sendable {
    public var id: String { name }
    public let name: String
    /// `nil` follows the default account.
    public let accountId: String?
    /// The assigned account's name, `nil` when the card follows the default account.
    public let accountName: String?
}

/// An account a card can be assigned to.
public struct ApplePayAccountOption: Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
}

/// What Settings › Apple Pay shows.
public struct ApplePaySetupViewState: Equatable, Sendable {
    /// Done steps, by item.
    public var done: Set<ApplePaySetupItem> = []
    public var cards: [ApplePayCardRow] = []
    public var accounts: [ApplePayAccountOption] = []
    /// Whether Add the shortcut can open a link: a build without one can't.
    public var canAddShortcut = false
    /// How many merchants have a learned category.
    public var merchantCount = 0

    /// Cards appear after the first payment, so a new user sees only Set up.
    public var showsCards: Bool { done.contains(.firstPayment) && !cards.isEmpty }
    /// The Merchants row appears after the first payment, like Cards, also while none is learned.
    public var showsMerchants: Bool { done.contains(.firstPayment) }
}

@MainActor
public protocol ApplePaySetupViewModelDeps {
    var applePaySetupStore: any ApplePaySetupStoring { get }
    var walletCardStore: any WalletCardStoring { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
    var merchantCategoryRepository: MerchantCategoryRepository { get }
    var notificationAuthorization: any NotificationAuthorizing { get }
    /// The iCloud link to the shortcut (`ApplePayShortcutLink`), `nil` when the build has none.
    var shortcutLink: URL? { get }
    var notificationSettingsURL: URL? { get }
    var analytics: any AnalyticsService { get }
}

/// Settings › Apple Pay: the setup checklist and the card → account mapping.
///
/// Shortcuts can't be read, so "added" and "automation" are ticked when their button is tapped;
/// "tested" and "first payment" are ticked by runs of the intent (`ApplePaySetupStore`), which can
/// happen while this screen is open or while the user is in Shortcuts: the screen follows the
/// store and reloads when the app becomes active again.
@MainActor
public final class ApplePaySetupViewModel: ObservableObject {
    public typealias Deps = ApplePaySetupViewModelDeps

    // MARK: - Public Variables

    @Published public private(set) var state = ApplePaySetupViewState()

    // MARK: - Constructors

    public init(
        deps: Deps,
        now: @escaping () -> Date = Date.init
    ) {
        self.deps = deps
        self.now = now
    }

    // MARK: - Public Methods

    /// Loads the screen and follows setup progress until the screen goes away. Call from `.task`.
    public func start() async {
        observeMerchants()
        await reload()
        for await _ in AsyncPublisher(deps.applePaySetupStore.progressPublisher) {
            guard !Task.isCancelled else { return }
            await reload()
        }
    }

    /// Reads everything again (the app became active: the user may come back from Shortcuts).
    ///
    /// Loads can overlap (a run of the intent, the app becoming active, an assignment): only the one
    /// started last updates the screen, so an older load finishing late can't bring back old ticks.
    public func reload() async {
        loadCount += 1
        let load = loadCount
        let permission = await deps.notificationAuthorization.permission()
        let accounts: [Account]?
        do {
            accounts = try await loadAccounts()
        } catch {
            // Only `CancellationError` reaches here (`loadAccounts` handles the rest).
            Logger.shared.info("\(Constants.logTag) Load cancelled; the screen keeps what it shows")
            return
        }
        guard load == loadCount else {
            Logger.shared.debug("\(Constants.logTag) A newer load replaces this one")
            return
        }
        apply(
            progress: deps.applePaySetupStore.progress,
            permission: permission,
            accounts: accounts
        )
    }

    /// The URL to open for a step's button, recording what the button stands for. `nil` when there
    /// is nothing to open (Allow notifications asks in place; a build without a shortcut link).
    public func tapped(_ item: ApplePaySetupItem) async -> URL? {
        switch item {
        case .addShortcut:
            deps.analytics.track(.applePaySetupTapped(step: .addShortcut))
            guard let link = deps.shortcutLink else {
                Logger.shared.error("\(Constants.logTag) This build has no shortcut link")
                return nil
            }
            deps.applePaySetupStore.record(.shortcutAdded, at: now())
            return link
        case .testShortcut:
            deps.analytics.track(.applePaySetupTapped(step: .testShortcut))
            return Constants.shortcutsApp
        case .turnOnAutomation:
            deps.analytics.track(.applePaySetupTapped(step: .turnOnAutomation))
            deps.applePaySetupStore.record(.automationOpened, at: now())
            return Constants.shortcutsAutomations
        case .allowNotifications:
            deps.analytics.track(.applePaySetupTapped(step: .allowNotifications))
            return await allowNotifications()
        case .firstPayment:
            return nil
        }
    }

    /// Sends the card's payments to `accountId`; `nil` follows the default account.
    public func assign(
        accountId: String?,
        toCard cardName: String
    ) async {
        deps.walletCardStore.assign(accountId: accountId, toCard: cardName)
        await reload()
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let now: () -> Date
    /// Counts loads, so only the newest one updates `state` (`reload()`).
    private var loadCount = 0
    private var merchantsCancellable: AnyCancellable?

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[ApplePaySetup]"
        static let shortcutsApp = URL(string: "shortcuts://")!
        /// Opens the Automation page. Shortcuts can't confirm where it landed.
        static let shortcutsAutomations = URL(string: "shortcuts://automations")!
    }
}

// MARK: - Private Methods

private extension ApplePaySetupViewModel {
    /// Keeps the Merchants row's count in step with the store. Once per view model.
    func observeMerchants() {
        guard merchantsCancellable == nil else { return }
        let repository = deps.merchantCategoryRepository
        // TODO(KEEP-136): read the stream with `for await` once this view model is @Observable.
        merchantsCancellable = AnyPublisher.following { repository.merchantCategoriesUpdates() }
            .map(\.count)
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] count in self?.state.merchantCount = count }
    }

    func apply(
        progress: ApplePaySetupProgress,
        permission: NotificationPermission,
        accounts: [Account]?
    ) {
        var done = Set<ApplePaySetupItem>()
        // A run of the intent proves the earlier steps, also when their buttons weren't used.
        if progress.shortcutAddedAt != nil || progress.shortcutTestedAt != nil || progress.firstPaymentAt != nil {
            done.insert(.addShortcut)
        }
        if progress.shortcutTestedAt != nil || progress.firstPaymentAt != nil { done.insert(.testShortcut) }
        if progress.automationOpenedAt != nil || progress.firstPaymentAt != nil { done.insert(.turnOnAutomation) }
        if permission == .allowed { done.insert(.allowNotifications) }
        if progress.firstPaymentAt != nil { done.insert(.firstPayment) }

        state = ApplePaySetupViewState(
            done: done,
            cards: cardRows(accounts: accounts),
            accounts: (accounts ?? []).map { ApplePayAccountOption(id: $0.id, name: $0.name) },
            canAddShortcut: deps.shortcutLink != nil,
            merchantCount: state.merchantCount
        )
    }

    /// The account ids the cards map to, or `nil` when they can't be read.
    ///
    /// The cards then show "Default account" and keep their assignments: an assignment is only cleared when its
    /// account is known to be gone.
    ///
    /// - Throws: `CancellationError` when the load was cancelled (the screen went away or became inactive).
    ///   Nothing failed, and the screen keeps what it shows.
    func loadAccounts() async throws -> [Account]? {
        do {
            return try await deps.getAccountsUseCase.execute()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read the accounts: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .account, operation: .read)
            return nil
        }
    }

    func cardRows(accounts: [Account]?) -> [ApplePayCardRow] {
        deps.walletCardStore.cards().map { card in
            guard let accounts else {
                return ApplePayCardRow(name: card.name, accountId: card.accountId, accountName: nil)
            }
            let accountId = deps.walletCardStore.assignedAccountId(
                forCard: card.name,
                existingAccountIds: Set(accounts.map(\.id))
            )
            let name = accountId.flatMap { id in accounts.first { $0.id == id }?.name }
            return ApplePayCardRow(name: card.name, accountId: accountId, accountName: name)
        }
    }

    /// Asks for banners when iOS still can.
    ///
    /// When the user turned them off, opens the app's page in the Settings app instead (iOS doesn't ask
    /// twice).
    func allowNotifications() async -> URL? {
        switch await deps.notificationAuthorization.permission() {
        case .denied:
            return deps.notificationSettingsURL
        case .notDetermined, .quiet:
            await deps.notificationAuthorization.requestFullPermissionIfNeeded()
            await reload()
            return nil
        case .allowed:
            return nil
        }
    }
}
