import CoreUI

/// The actions of the currency picker.
public enum CurrenciesActions: ViewAction {
    case selectCurrency(Currency)

    public var id: String {
        switch self {
        case .selectCurrency:
            return "selectCurrency"
        }
    }
}
