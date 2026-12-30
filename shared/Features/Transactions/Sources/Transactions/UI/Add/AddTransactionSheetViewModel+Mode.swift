import Analytics
import CoreDomain
import Foundation

public extension AddTransactionSheetViewModel {
    enum Mode: Equatable {
        case create(prefill: AddTransactionPrefill? = nil)
        case copy(transactionId: String)
        case edit(transactionId: String)
        case editDraft(draftId: String)
    }
}

extension AddTransactionSheetViewModel.Mode {
    var isEditing: Bool {
        if case .edit = self { true } else { false }
    }

    var isCopy: Bool {
        if case .copy = self { true } else { false }
    }

    /// The draft this form confirms. A confirmed draft is saved as a new transaction (not an edit).
    var confirmedDraftId: String? {
        if case .editDraft(let id) = self { id } else { nil }
    }

    /// Whether the form was opened from a voice entry, even if voice recognised nothing but words.
    var isVoiceEntry: Bool {
        if case .create(let prefill?) = self, case .voice = prefill.source { true } else { false }
    }

    /// The fields voice filled in, which the sheet outlines for a moment. Empty for other entries.
    var voiceFilledFields: Set<AddTransactionPrefill.Field> {
        if case .create(let prefill?) = self, case .voice(let filled) = prefill.source { filled } else { [] }
    }

    /// How a new transaction from this form counts in analytics (copies are told apart by the caller).
    var createEntryMethod: AnalyticsEntryMethod {
        confirmedDraftId != nil || isVoiceEntry ? .voice : .manual
    }
}
