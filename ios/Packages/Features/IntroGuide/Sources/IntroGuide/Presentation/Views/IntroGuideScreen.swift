import SwiftUI

/// The first-launch intro: shows the first pending step full screen. `AppRootView` lays it over the tabs
/// while `IntroGuideStatusProviding.isPending`; each step answers itself through the ViewModel.
struct IntroGuideScreen: View {
    // MARK: - Constructors

    init(viewModel: @autoclosure @escaping () -> IntroGuideViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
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

    @StateObject private var viewModel: IntroGuideViewModel
}
