import CoreDomain
import CoreUI

/// The actions of the voice capture sheet.
public enum VoiceInputActions: ViewAction {
    /// The user left without a result.
    case close
    /// The capture finished: open the Add Transaction sheet with what was understood.
    case openTransaction(prefill: AddTransactionPrefill)

    public var id: String {
        switch self {
        case .close:
            "voiceInput.close"
        case .openTransaction:
            "voiceInput.openTransaction"
        }
    }
}
