import SwiftUI

/// What a currency picker is choosing; decides its title and which currency is checked.
public enum CurrencyPickerPurpose: Hashable, Sendable {
    /// An account's currency; `selectedCurrencyId` is the account's current one, if any.
    case accountCurrency(selectedCurrencyId: String?)
    /// The app's default currency (Settings).
    case defaultCurrency
}

/// Factory for building Currencies feature views. Used by routers to obtain view instances while keeping action handling in the router.
public protocol CurrenciesViewsFactory {
    /// Builds the management list (Settings › Currencies): rates, pinning, tap opens details.
    func buildCurrenciesListView() -> AnyView

    /// Builds a picker that sends `CurrenciesActions.selectCurrency` when a row is tapped.
    func buildCurrencyPickerView(purpose: CurrencyPickerPurpose) -> AnyView

    /// Builds the currency details screen for a given currency.
    func buildCurrencyDetailsView(currency: Currency) -> AnyView
}
