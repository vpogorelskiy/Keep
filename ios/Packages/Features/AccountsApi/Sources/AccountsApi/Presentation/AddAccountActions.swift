import CoreDomain
import CoreUI

/// The pickers the account form opens.
public enum AddAccountActions: ViewAction {
    case selectType
    case selectCurrency
    case selectIcon

    public var id: String {
        switch self {
        case .selectType:
            return "addAccount-selectType"
        case .selectCurrency:
            return "addAccount-selectCurrency"
        case .selectIcon:
            return "addAccount-selectIcon"
        }
    }
}

/// Sent by the account type picker; the router passes the type to the form and pops the picker.
public enum AccountTypePickerActions: ViewAction {
    case select(AccountType)

    public var id: String {
        switch self {
        case .select(let type):
            return "accountTypePicker-select-\(type.rawValue)"
        }
    }
}
