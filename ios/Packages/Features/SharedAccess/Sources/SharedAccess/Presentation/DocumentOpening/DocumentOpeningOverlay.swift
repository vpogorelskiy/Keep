import Assets
import CoreUI
import CoreUtilities
import SharedAccessApi
import StorageApi
import SwiftUI

/// Covers the app while a file the user chose opens, if that takes noticeably long. Says when iCloud
/// is downloading the file, and offers Cancel once the open has run for a while. Opens the app
/// started itself never show it: the app stays usable while they run.
struct DocumentOpeningOverlay: View {
    let documentOpenCoordinator: any DocumentOpenCoordinating

    @State private var isVisible = false
    @State private var showsCancel = false

    private var isOpening: Bool {
        if case .opening(_, .userChosen) = documentOpenCoordinator.availability { true } else { false }
    }

    private var isDownloading: Bool {
        if case .opening(true, _) = documentOpenCoordinator.availability { true } else { false }
    }

    var body: some View {
        ZStack {
            if isVisible {
                AppColors.Background.dimming
                    .ignoresSafeArea()
                VStack(spacing: Spacing.md) {
                    ProgressView()
                    Text(isDownloading
                         ? Strings.Common.documentDownloading
                         : Strings.Common.documentOpening)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                        .multilineTextAlignment(.center)
                    if showsCancel {
                        Button(Strings.Common.cancel) { documentOpenCoordinator.cancelOpen() }
                            .font(AppFonts.bodyBold)
                    }
                }
                .padding(Spacing.lg)
                .frame(maxWidth: Constants.cardMaxWidth)
                .background(AppColors.Background.surface, in: RoundedRectangle(cornerRadius: CornerRadius.card))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(UITestIdentifiers.Document.openingOverlay)
                .padding(Spacing.lg)
                .transition(.opacity)
            }
        }
        .animation(.default, value: isVisible)
        .animation(.default, value: showsCancel)
        .task(id: isOpening) {
            isVisible = false
            showsCancel = false
            guard isOpening else { return }
            do {
                try await Task.sleep(for: Constants.overlayDelay)
                isVisible = true
                try await Task.sleep(for: Constants.cancelDelay)
                showsCancel = true
            } catch {
                // Only CancellationError: the open finished or the view went away, so nothing to show.
                Logger.shared.info("[DocumentOpeningOverlay] Overlay timer cancelled: \(error)")
            }
        }
    }

    private enum Constants {
        /// Opens that finish sooner don't flash the overlay.
        static let overlayDelay: Duration = .milliseconds(500)
        static let cancelDelay: Duration = .seconds(3)
        static let cardMaxWidth: CGFloat = 320
    }
}
