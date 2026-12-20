import Analytics
import AppLock
import Assets
import CoreUI
import CoreUtilities
import FactoryKit
import SwiftUI

/// The app root: installs the environment and hosts the tab bar (`MainTabView`).
///
/// `MainTabView` owns the tab bar and its sheets (transaction form, favorite form,
/// voice input, account form, Settings). The root installs `\.analyticsService` for the subtree.
/// State and actions live in `AppRootViewModel`; startup work runs from
/// `AppLaunchTasks`. Built by `AppRootViewFactory`. When the space file can't be used,
/// `DocumentRecoveryScreen` covers everything until there is a valid file again. Until the user answers
/// the first-launch intro (IntroGuide: "Share usage statistics", ADR 0050), it covers the tabs (recovery
/// comes first). App lock's
/// lock screen and app-switcher cover sit above all of it, in their own window (`appLockScene`).
struct AppRootView: View {
    // MARK: - Private Variables

    @StateObject private var viewModel: AppRootViewModel
    @StateObject private var recoveryViewModel: DocumentRecoveryViewModel
    /// The first-launch intro, built by `IntroGuideViewsFactory`; shown while `isShowingIntroGuide`.
    private let introGuide: AnyView

    #if DEBUG
    /// Developer-only: `--design-system-gallery` opens the design system gallery on launch.
    @State private var showingDesignSystemGallery = CommandLine.arguments.contains(AppLaunchArguments.designSystemGallery)
    #endif

    @AppStorage("appColorScheme") private var storedThemeRaw: String = "system"

    // MARK: - Computed Properties

    private var appColorScheme: ColorScheme? {
        AppColorScheme(rawValue: storedThemeRaw)?.colorScheme
    }

    private var isShowingRecovery: Bool {
        recoveryViewModel.screen != nil
    }

    /// The intro waits while the recovery screen is up.
    private var isShowingIntroGuide: Bool {
        viewModel.isShowingIntroGuide && !isShowingRecovery
    }

    // MARK: - Constructors

    init(
        viewModel: @autoclosure @escaping () -> AppRootViewModel,
        recoveryViewModel: @autoclosure @escaping () -> DocumentRecoveryViewModel,
        introGuide: AnyView
    ) {
        _viewModel = StateObject(wrappedValue: viewModel())
        _recoveryViewModel = StateObject(wrappedValue: recoveryViewModel())
        self.introGuide = introGuide
    }

    // MARK: - Public Methods

    var body: some View {
        MainTabView(dismissPresentations: viewModel.dismissPresentationsPublisher)
        .accessibilityHidden(isShowingRecovery || isShowingIntroGuide)
        .overlay {
            if isShowingIntroGuide {
                introGuide
            }
        }
        .overlay {
            if isShowingRecovery {
                DocumentRecoveryScreen(viewModel: recoveryViewModel)
            }
        }
        .overlay {
            DocumentOpeningOverlay(availability: viewModel.availability, onCancel: viewModel.cancelOpen)
        }
        .onChange(of: isShowingRecovery) { _, isShowing in
            if isShowing {
                viewModel.dismissEverythingPresented()
            }
        }
        .alert(
            Strings.Common.documentOpenFailedTitle,
            isPresented: $viewModel.isShowingOpenError,
            presenting: viewModel.documentOpenError
        ) { _ in
            Button(Strings.Common.ok, role: .cancel) {}
        } message: { error in
            Text(error.alertMessage)
        }
        .viewActionAnalyticsHandler { action in
            ViewActionAnalyticsMapper.event(for: action).map { Container.shared.analyticsService().track($0) }
        }
        .environment(\.analyticsService, Container.shared.analyticsService())
        .preferredColorScheme(appColorScheme)
        // Above everything this view presents, in a window of its own (ADR 0035).
        .appLockScene(
            controller: Container.shared.appLockController(),
            presenter: Container.shared.appLockWindowPresenter()
        )
        .onOpenURL { url in
            if viewModel.handleOpenURL(url, isRecoveryShowing: isShowingRecovery) == .recoveryPrompt {
                recoveryViewModel.confirmIncomingFile(url)
            }
        }
        #if DEBUG
        .fullScreenCover(isPresented: $showingDesignSystemGallery) {
            NavigationStack {
                DesignSystemGalleryView { showingDesignSystemGallery = false }
            }
        }
        #endif
    }
}
