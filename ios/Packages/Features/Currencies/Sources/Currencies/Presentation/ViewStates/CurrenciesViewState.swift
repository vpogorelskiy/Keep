import CurrenciesApi
import Foundation

public enum CurrenciesViewState: Equatable {
    case idle
    case loading
    case loaded([Currency])
    case error(String)
}

/// Which job the currencies list does.
public enum CurrenciesListMode: Equatable {
    /// Choose a currency; rows show a checkmark and send `selectCurrency`.
    case picker(CurrencyPickerPurpose)
    /// Settings › Currencies: rates, a Default Currency section, rows open details.
    case manage
}

/// The list section a row is drawn in; subtitles differ per section.
public enum CurrencyListSection: Equatable {
    case defaultCurrency
    case pinned
    case all
    case search
}
