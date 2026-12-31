import CoreDomain
import CoreUI
import FactoryKit
import SwiftUI
import VoiceInputApi

/// The voice sheet: it closes itself on Cancel, and hands over what it understood.
struct VoiceCaptureSheetHost: View {
    // MARK: - Public Variables

    let onResult: (AddTransactionPrefill) -> Void

    // MARK: - UI Structure

    var body: some View {
        Container.shared.voiceInputViewsFactory().buildVoiceCaptureView()
            .actionHandler { action in
                guard let action = action as? VoiceInputActions else { return }
                switch action {
                case .close:
                    dismiss()
                case .openTransaction(let prefill):
                    onResult(prefill)
                }
            }
    }

    // MARK: - Private Variables

    @Environment(\.dismiss)
    private var dismiss
}
