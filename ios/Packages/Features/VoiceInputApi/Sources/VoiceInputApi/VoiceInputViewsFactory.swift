import SwiftUI

/// Builds the voice input screens.
public protocol VoiceInputViewsFactory {
    /// The voice sheet's content; it records from the moment it appears.
    @MainActor
    func buildVoiceCaptureView() -> AnyView

    /// Settings › Voice recognition language. nil stands for the device language.
    @MainActor
    func buildVoiceLanguagePickerView(
        selectedIdentifier: String?,
        onSelect: @escaping (String?) -> Void
    ) -> AnyView
}
