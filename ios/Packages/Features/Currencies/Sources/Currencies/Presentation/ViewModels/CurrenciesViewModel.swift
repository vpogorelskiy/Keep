import AccountsApi
import Assets
import Combine
import CoreUtilities
import CurrenciesApi
import Foundation

@MainActor
public protocol CurrenciesViewModelDeps {
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
}

@MainActor
public final class CurrenciesViewModel: ObservableObject {
    public typealias Deps = CurrenciesViewModelDeps

    // MARK: - Public Variables

    public let mode: CurrenciesListMode

    @Published public private(set) var state: CurrenciesViewState = .idle
    @Published public var searchQuery: String = ""
    @Published public private(set) var pinnedIds: [String] = []
    @Published public private(set) var accountCounts: [String: Int] = [:]
    @Published public private(set) var defaultCurrencyId: String

    public var title: String {
        switch mode {
        case .manage: Strings.Currencies.title
        case .picker(.defaultCurrency): Strings.Currencies.defaultCurrency
        case .picker(.accountCurrency): Strings.Currencies.pickerTitle
        }
    }

    public var isManaging: Bool {
        mode == .manage
    }

    /// The checked currency in picker mode.
    public var selectedCurrencyId: String? {
        switch mode {
        case .manage: nil
        case .picker(.defaultCurrency): defaultCurrencyId
        case .picker(.accountCurrency(let selectedId)): selectedId?.uppercased()
        }
    }

    public var isSearching: Bool {
        !normalizedQuery.isEmpty
    }

    /// Management mode shows the default currency in its own section.
    public var defaultCurrency: Currency? {
        guard isManaging else { return nil }
        return currenciesById[defaultCurrencyId]
    }

    public var pinnedCurrencies: [Currency] {
        let byId = currenciesById
        return pinnedIds
            .filter { !(isManaging && $0 == defaultCurrencyId) }
            .compactMap { byId[$0] }
    }

    /// Everything not pinned (and not the default), alphabetical.
    public var otherCurrencies: [Currency] {
        let pinned = Set(pinnedIds).union([defaultCurrencyId])
        return currencies.filter { !pinned.contains($0.id) }
    }

    /// Matches by localized or English name, code, country or symbol; pinned matches first.
    public var searchResults: [Currency] {
        let query = normalizedQuery
        guard !query.isEmpty else { return [] }
        let matches = currencies.filter { Self.matches($0, query: query) }
        let pinned = Set(pinnedIds)
        return matches.filter { pinned.contains($0.id) } + matches.filter { !pinned.contains($0.id) }
    }

    public var ratesFooter: String {
        guard let date = deps.userDefaultsStorage.currencyRatesLastUpdatedDate else {
            return Strings.Currencies.ratesNeverUpdated
        }
        return Strings.Currencies.ratesUpdated(Self.dayFormatter.string(from: date))
    }

    // MARK: - Constructors

    public init(
        deps: Deps,
        mode: CurrenciesListMode
    ) {
        self.deps = deps
        self.mode = mode
        self.defaultCurrencyId = deps.userDefaultsStorage.defaultCurrencyId
    }

    // MARK: - Public Methods

    public func load() {
        guard case .idle = state else { return }
        state = .loading
        subscribe()
        Task {
            do {
                apply(try await deps.getCurrenciesUseCase.execute())
            } catch {
                state = .error(error.localizedDescription)
            }
            await reloadAccounts()
        }
    }

    /// Account counts drive the pinned subtitles; reloaded when the list reappears.
    public func reloadAccounts() async {
        do {
            accountCounts = try await deps.getAccountsUseCase.execute().reduce(into: [:]) { counts, account in
                counts[account.currencyCode.uppercased(), default: 0] += 1
            }
        } catch is CancellationError {
            Logger.shared.info("[Currencies] Counting accounts was cancelled")
        } catch {
            // Not tracked: the counts only explain why a currency is pinned. Shown counts stay.
            Logger.shared.error("[Currencies] Loading accounts failed: \(error)")
        }
    }

    public func isPinned(_ currency: Currency) -> Bool {
        pinnedIds.contains(currency.id)
    }

    /// The default currency is always pinned.
    public func canTogglePin(_ currency: Currency) -> Bool {
        currency.id != defaultCurrencyId
    }

    public func togglePin(_ currency: Currency) {
        guard canTogglePin(currency) else { return }
        deps.currencyPreferencesStore.setPinned(!isPinned(currency), currencyId: currency.id)
    }

    public func subtitle(for currency: Currency, in section: CurrencyListSection) -> String {
        if isManaging, section != .defaultCurrency {
            let line = rateFormatter.rateLine(
                currencyId: currency.id,
                baseId: defaultCurrencyId,
                basePerUnit: CurrencyRateFormatter.basePerUnit(currency)
            )
            return line ?? Strings.Currencies.noRate
        }
        guard section == .pinned else {
            return [currency.id, currency.country].joined(separator: Constants.separator)
        }
        var parts = [currency.id]
        if currency.id == defaultCurrencyId { parts.append(Strings.Currencies.defaultLabel) }
        if let count = accountCounts[currency.id], count > 0 { parts.append(Strings.Currencies.accountsCount(count)) }
        return parts.joined(separator: Constants.separator)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let rateFormatter = CurrencyRateFormatter()
    private var cancellables = Set<AnyCancellable>()

    private var currencies: [Currency] {
        guard case .loaded(let currencies) = state else { return [] }
        return currencies
    }

    private var currenciesById: [String: Currency] {
        Dictionary(currencies.map { ($0.id, $0) }) { first, _ in first }
    }

    private var normalizedQuery: String {
        Self.normalize(searchQuery.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    // MARK: - Constants

    private enum Constants {
        static let separator = " · "
    }
}

// MARK: - Private Methods

private extension CurrenciesViewModel {
    func subscribe() {
        deps.currencyPreferencesStore.pinnedCurrencyIdsPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] ids in
                guard let self else { return }
                defaultCurrencyId = deps.userDefaultsStorage.defaultCurrencyId
                pinnedIds = ids
            }
            .store(in: &cancellables)

        deps.observeCurrenciesUseCase.execute()
            .filter { !$0.isEmpty }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] currencies in
                guard let self else { return }
                defaultCurrencyId = deps.userDefaultsStorage.defaultCurrencyId
                apply(currencies)
            }
            .store(in: &cancellables)
    }

    func apply(_ currencies: [Currency]) {
        let sorted = currencies.sorted {
            $0.localizedName.localizedStandardCompare($1.localizedName) == .orderedAscending
        }
        state = .loaded(sorted)
    }

    static func matches(_ currency: Currency, query: String) -> Bool {
        [currency.localizedName, currency.name, currency.id, currency.country, currency.symbol]
            .contains { normalize($0).contains(query) }
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}
