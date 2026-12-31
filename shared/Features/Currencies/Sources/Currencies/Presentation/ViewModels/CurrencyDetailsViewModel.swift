#if canImport(SkipFuse)
import SkipFuse
#endif
import AccountsApi
import Assets
import CoreDomain
import CoreUtilities
import CurrenciesApi
import Foundation
import Observation

@MainActor
public protocol CurrencyDetailsViewModelDeps {
    var currenciesStore: CurrenciesStoreProtocol { get }
    var currencyPreferencesStore: CurrencyPreferencesStoreProtocol { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
}

/// Currency details: rate in both directions, custom rate, pin, accounts, default currency.
///
/// Edits are a draft: nothing is stored until `save()`, which the screen's ✓ calls.
@MainActor
@Observable
public final class CurrencyDetailsViewModel {
    public typealias Deps = CurrencyDetailsViewModelDeps

    // MARK: - Public Variables

    public let currency: Currency
    public let defaultCurrencyId: String

    public private(set) var marketBasePerUnit: Double?
    public private(set) var accounts: [Account] = []
    public private(set) var isCustomRateEnabled: Bool
    public var customRateText: String
    public var isPinned: Bool
    /// Draft of the "Default Currency" switch; applied by `save()`.
    public var makesDefault = false

    /// Whether this currency is the default already. Such a currency has nothing to edit.
    public var isDefault: Bool {
        currency.id == defaultCurrencyId
    }

    public var isRateSectionVisible: Bool {
        !isDefault && !makesDefault
    }

    /// The Pin to Top switch: the default currency, current or about to be, is always pinned.
    public var isPinToggleLocked: Bool {
        isDefault || makesDefault
    }

    /// ✓ is active only for a valid change.
    public var canSave: Bool {
        !isDefault && hasChanges && isDraftValid
    }

    /// "CODE · Country" under the name.
    public var codeLine: String {
        [currency.id, currency.country].joined(separator: Constants.separator)
    }

    /// "1 EUR".
    public var unitLabel: String {
        Self.unit(currency.id)
    }

    /// "1 RSD".
    public var inverseUnitLabel: String {
        Self.unit(defaultCurrencyId)
    }

    /// "117.18 RSD", or nil without a market rate.
    public var rateValue: String? {
        marketBasePerUnit.map { "\(rateFormatter.format($0)) \(defaultCurrencyId)" }
    }

    /// "0.00853 EUR"; a dash while the custom rate is invalid, nil without a market rate.
    public var inverseRateValue: String? {
        if isCustomRateEnabled {
            return draftBasePerUnit.map(inverseValue) ?? Constants.noValue
        }
        return marketBasePerUnit.map(inverseValue)
    }

    /// Shown for a non-empty invalid custom rate; an empty field only keeps ✓ disabled.
    public var rateError: String? {
        guard isCustomRateEnabled, !customRateText.isEmpty, draftBasePerUnit == nil else { return nil }
        return Strings.Currencies.exchangeRateError
    }

    public var rateFooter: String {
        if isCustomRateEnabled {
            let marketLine = rateFormatter.rateLine(
                currencyId: currency.id,
                baseId: defaultCurrencyId,
                basePerUnit: marketBasePerUnit
            )
            return Strings.Currencies.rateCustomFooter(marketLine ?? Strings.Currencies.noRate)
        }
        guard marketBasePerUnit != nil else { return Strings.Currencies.noRateFooter }
        guard let date = deps.userDefaultsStorage.currencyRatesLastUpdatedDate else {
            return Strings.Currencies.ratesNeverUpdated
        }
        return Strings.Currencies.ratesUpdated(Self.dayFormatter.string(from: date))
    }

    /// Why the currency is pinned, or nil.
    public var pinFooter: String? {
        if isPinToggleLocked { return Strings.Currencies.defaultAlwaysPinned }
        return accounts.isEmpty ? nil : Strings.Currencies.accountsUseCurrency(accounts.count)
    }

    // MARK: - Constructors

    public init(
        deps: Deps,
        currency: Currency
    ) {
        self.deps = deps
        self.currency = currency
        let defaultId = deps.userDefaultsStorage.defaultCurrencyId
        let customRate = deps.currencyPreferencesStore.customRate(currencyId: currency.id, baseCode: defaultId)
        let customText = customRate.map { CurrencyRateFormatter().editableText($0) } ?? ""
        let pinned = deps.currencyPreferencesStore.pinnedCurrencyIds.contains(currency.id)
        self.defaultCurrencyId = defaultId
        self.savedCustomRate = customRate
        self.savedIsPinned = pinned
        self.isPinned = pinned
        self.isCustomRateEnabled = customRate != nil
        self.customRateText = customText
        self.seed = customRate.map { RateSeed(text: customText, value: $0) }
    }

    // MARK: - Public Methods

    public func load() async {
        await loadMarketRate()
        do {
            accounts = try await deps.getAccountsUseCase.execute()
                .filter { $0.currencyCode.uppercased() == currency.id }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        } catch is CancellationError {
            Logger.shared.info("[Currencies] Loading the currency's accounts was cancelled")
        } catch {
            // Not tracked: the Accounts section is extra information, the rest of the screen works. Shown accounts stay.
            Logger.shared.error("[Currencies] Loading the currency's accounts failed: \(error)")
        }
    }

    /// Turning the custom rate on pre-fills the field with the saved custom rate or the market rate.
    public func setCustomRateEnabled(_ enabled: Bool) {
        isCustomRateEnabled = enabled
        guard enabled else { return }
        let value = savedCustomRate ?? marketBasePerUnit
        let text = value.map { rateFormatter.editableText($0) } ?? ""
        seed = value.map { RateSeed(text: text, value: $0) }
        customRateText = text
    }

    /// Applies the draft. Returns true when the screen should close. Rates for a new default
    /// refresh in the background, so ✓ doesn't wait for the network.
    @discardableResult
    public func save() -> Bool {
        guard canSave else { return false }
        if makesDefault {
            let useCase = deps.setDefaultCurrencyUseCase
            let currencyId = currency.id
            Task { await useCase.execute(currencyId: currencyId) }
            return true
        }
        if isPinned != savedIsPinned {
            deps.currencyPreferencesStore.setPinned(isPinned, currencyId: currency.id)
        }
        let customRate = isCustomRateEnabled ? draftBasePerUnit : nil
        if customRate != savedCustomRate {
            deps.currencyPreferencesStore.setCustomRate(customRate, currencyId: currency.id, baseCode: defaultCurrencyId)
        }
        return true
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let rateFormatter = CurrencyRateFormatter()
    private let savedCustomRate: Double?
    private let savedIsPinned: Bool
    private var seed: RateSeed?

    /// The custom rate in the field. An untouched pre-filled field keeps the exact value, since
    /// its text is rounded for display.
    private var draftBasePerUnit: Double? {
        if let seed, seed.text == customRateText { return seed.value }
        return rateFormatter.parse(customRateText)
    }

    private var hasChanges: Bool {
        if makesDefault || isPinned != savedIsPinned { return true }
        return isCustomRateEnabled ? draftBasePerUnit != savedCustomRate : savedCustomRate != nil
    }

    /// A hidden rate section can't block ✓: its draft is ignored when making this the default.
    private var isDraftValid: Bool {
        makesDefault || !isCustomRateEnabled || draftBasePerUnit != nil
    }

    /// Made for each use: the app language can change while the app runs.
    private static var dayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = .app
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.doesRelativeDateFormatting = true
        return formatter
    }

    // MARK: - Constants

    private enum Constants {
        static let separator = " · "
        static let noValue = "—"
    }
}

/// A pre-filled custom rate: the text shown and the exact value behind it.
private struct RateSeed {
    let text: String
    let value: Double
}

// MARK: - Private Methods

private extension CurrencyDetailsViewModel {
    static func unit(_ code: String) -> String {
        "1 \(code)"
    }

    func inverseValue(_ basePerUnit: Double) -> String {
        "\(rateFormatter.format(1 / basePerUnit)) \(currency.id)"
    }

    /// The fetched rate, without custom rates: the daily market rate.
    func loadMarketRate() async {
        let fetched = try? await deps.currenciesStore.getCurrencies()
        let current = fetched?.first { $0.id == currency.id }
        marketBasePerUnit = current.flatMap(CurrencyRateFormatter.basePerUnit)
    }
}
