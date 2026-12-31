import SwiftUI

/// The first-launch intro: shows the first pending step full screen. The app's root view shows it over
/// the tabs (iOS) or in their place (Android) while `IntroGuideStatusProviding.isPending`; each step answers itself through the ViewModel.
struct IntroGuideScreen: View {
    // MARK: - Constructors

    init(viewModel: @autoclosure @escaping () -> IntroGuideViewModel) {
        _viewModel = State(wrappedValue: viewModel())
    }

    // MARK: - UI Structure

    var body: some View {
        switch viewModel.currentStep {
        case .analyticsConsent:
            AnalyticsConsentScreen(onChoice: viewModel.chooseAnalyticsConsent(shared:))
        case nil:
            EmptyView()
        }
    }

    // MARK: - Private Variables

    @State private var viewModel: IntroGuideViewModel
}
