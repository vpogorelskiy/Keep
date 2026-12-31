import ActionAnalytics
import Analytics
import Assets
import CoreUI
import CoreUtilities
import FactoryKit
import Monetization
import MonetizationApi
import SharedAccessApi
import SwiftUI

/// The app root: installs the environment and hosts the tab bar (`MainTabView`).
///
/// `MainTabView` owns the tab bar and its sheets (transaction form, favorite form,
/// voice input, account form, Settings). The root installs `\.analyticsService` for the subtree.
/// State and actions live in `AppRootViewModel`; startup work runs from
/// `AppLaunchTasks`. Built by `AppRootViewFactory`. When the space file can't be used,
/// SharedAccess's recovery screen covers everything until there is a valid file again. Until the user answers
/// the first-launch intro (IntroGuide: "Share usage statistics", ADR 0050), it covers the tabs (recovery
/// comes first). App lock's
/// lock screen and app-switcher cover sit above all of it, in their own window (`appLockScene`, applied by
/// Integration's `KeepRootView`).
struct AppRootView: View {
    // MARK: - Private Variables

    @State private var viewModel: AppRootViewModel
    /// Whether the recovery screen is needed; SharedAccess's view model behind ``recoveryScreen``.
    private let recovery: any DocumentRecoveryHandling
    /// The recovery screen, built by `SharedAccessViewsFactory`; shown while ``isShowingRecovery``.
    private let recoveryScreen: AnyView
    /// Shows while a file the user chose opens; built by `SharedAccessViewsFactory`.
    private let openingOverlay: AnyView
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
        recovery.isShowing
    }

    /// The intro waits while the recovery screen is up.
    private var isShowingIntroGuide: Bool {
        viewModel.isShowingIntroGuide && !isShowingRecovery
    }

    // MARK: - Constructors

    init(
        viewModel: @autoclosure @escaping () -> AppRootViewModel,
        recovery: any DocumentRecoveryHandling,
        recoveryScreen: AnyView,
        openingOverlay: AnyView,
        introGuide: AnyView
    ) {
        _viewModel = State(wrappedValue: viewModel())
        self.recovery = recovery
        self.recoveryScreen = recoveryScreen
        self.openingOverlay = openingOverlay
        self.introGuide = introGuide
    }

    // MARK: - Public Methods

    var body: some View {
        MainTabView(dismissPresentationsRequests: viewModel.dismissPresentationsRequests)
        .accessibilityHidden(isShowingRecovery || isShowingIntroGuide)
        .overlay {
            if isShowingIntroGuide {
                introGuide
            }
        }
        .overlay {
            if isShowingRecovery {
                recoveryScreen
                    #if ALLOW_IAP_BYPASS
                    .overlay(alignment: .topTrailing) { stopSimulationButton }
                    #endif
            }
        }
        .overlay {
            openingOverlay
        }
        .onChange(of: isShowingRecovery) { _, isShowing in
            if isShowing {
                viewModel.dismissEverythingPresented()
            } else {
                recovery.screenClosed()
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
        .environment(\.donationService, Container.shared.donationService())
        .environment(\.donationViewsFactory, Container.shared.donationViewsFactory())
        .preferredColorScheme(appColorScheme)
        .onOpenURL { url in
            if viewModel.handleOpenURL(url, isRecoveryShowing: isShowingRecovery) == .recoveryPrompt {
                recovery.confirmIncomingFile(url)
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

    #if ALLOW_IAP_BYPASS
    /// Developer builds only: the recovery screen blocks Settings, so simulations end from here.
    @ViewBuilder private var stopSimulationButton: some View {
        if UITestLaunchConfigurator.recoveryCaseName == nil {
            Button(Constants.stopSimulation) {
                Task { await Container.shared.appUIDeps().stopDocumentFailureSimulation() }
            }
            .font(.footnote)
            .padding(.horizontal, Spacing.md)
        }
    }

    private enum Constants {
        static let stopSimulation = "Stop Simulation"
    }
    #endif
}
