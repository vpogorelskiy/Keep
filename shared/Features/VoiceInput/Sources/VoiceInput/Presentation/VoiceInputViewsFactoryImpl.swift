import Foundation
import SwiftUI
import VoiceInputApi

public protocol VoiceInputViewsFactoryImplDeps: VoiceCaptureViewModelDeps {
    /// The languages the picker offers (``VoiceRecognitionLanguage/available(supported:)``).
    var availableVoiceLocales: [Locale] { get }
    /// The device's locale, which the picker's Default stands for.
    var deviceLocale: Locale { get }
}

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
        AnyView(VoiceLanguagePickerView(
            available: deps.availableVoiceLocales,
            deviceLocale: deps.deviceLocale,
            selectedIdentifier: selectedIdentifier,
            onSelect: onSelect
        ))
    }

    // MARK: - Private Variables

    private let deps: VoiceInputViewsFactoryImplDeps
}

/// Owns the view model for as long as the sheet is on screen.
struct VoiceCaptureContainerView: View {
    // MARK: - Constructors

    /// Creates a view model that SwiftUI keeps only the first time.
    ///
    /// Re-renders of the presenting screen rebuild this view and discard the view models they make, so
    /// the view model's `init` only stores and binds.
    @MainActor
    init(deps: VoiceInputViewsFactoryImplDeps) {
        _viewModel = State(wrappedValue: VoiceCaptureViewModel(deps: deps))
    }

    // MARK: - UI Structure

    var body: some View {
        VoiceCaptureSheet(viewModel: viewModel)
    }

    // MARK: - Private Variables

    @State private var viewModel: VoiceCaptureViewModel
}
