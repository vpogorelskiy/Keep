import SwiftUI
import VoiceInputApi

public protocol VoiceInputViewsFactoryImplDeps: VoiceCaptureViewModelDeps {}

public final class VoiceInputViewsFactoryImpl: VoiceInputViewsFactory {
    // MARK: - Constructors

    public init(deps: VoiceInputViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    @MainActor
    public func buildVoiceCaptureView() -> AnyView {
        AnyView(VoiceCaptureContainerView(deps: deps))
    }

    @MainActor
    public func buildVoiceLanguagePickerView(
        selectedIdentifier: String?,
        onSelect: @escaping (String?) -> Void
    ) -> AnyView {
        AnyView(VoiceLanguagePickerView(selectedIdentifier: selectedIdentifier, onSelect: onSelect))
    }

    // MARK: - Private Variables

    private let deps: VoiceInputViewsFactoryImplDeps
}

/// Owns the view model for as long as the sheet is on screen.
private struct VoiceCaptureContainerView: View {
    // MARK: - Constructors

    @MainActor
    init(deps: VoiceInputViewsFactoryImplDeps) {
        _viewModel = StateObject(wrappedValue: VoiceCaptureViewModel(deps: deps))
    }

    // MARK: - UI Structure

    var body: some View {
        VoiceCaptureSheet(viewModel: viewModel)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: VoiceCaptureViewModel
}
