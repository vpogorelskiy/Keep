import Analytics
import Assets
import CoreUI
#if ALLOW_IAP_BYPASS
import FactoryKit
#endif
import StorageApi
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Blocks the app until it has a valid space file: full-screen, with no way to dismiss it.
///
/// Sits over `MainTabView` as an overlay, so the file pickers present over it normally.
struct DocumentRecoveryScreen: View {
    // MARK: - Constructors

    init(viewModel: DocumentRecoveryViewModel) {
        self.viewModel = viewModel
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    card
                    footnote
                }
                .padding(.top, Spacing.lg)
            }
            bottomActions
        }
        .padding(.horizontal, Spacing.md)
        .background(AppColors.Background.sheet.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier(UITestIdentifiers.DocumentRecovery.screen)
        #if ALLOW_IAP_BYPASS
        .overlay(alignment: .topTrailing) { stopSimulationButton }
        #endif
        .trackScreen(.documentRecovery)
        .sheet(isPresented: $viewModel.isPickingFile) {
            DocumentBrowserSheet(
                contentTypes: [keepDocumentType],
                allowsDocumentCreation: false,
                onOpen: viewModel.openPickedFile,
                isPresented: $viewModel.isPickingFile
            )
        }
        .sheet(isPresented: isExportingFile) {
            if let fileURL = viewModel.exportFileURL {
                DocumentExportPicker(fileURL: fileURL, onExported: viewModel.adoptExportedFile)
            }
        }
        .background(shareSheet)
        .alert(
            Strings.AppUI.openFileWarningTitle,
            isPresented: isConfirmingIncomingFile
        ) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Common.confirm, role: .destructive) {
                viewModel.openIncomingFile()
            }
            .disabled(viewModel.isBusy)
        } message: {
            Text(Strings.AppUI.openFileWarningMessage)
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            Image(systemName: copy.icon)
                // swiftlint:disable:next fixed_font_size - the glyph fills the fixed-size hero circle
                .font(.system(size: Constants.heroIconSize))
                .foregroundStyle(copy.iconTint)
                .frame(width: Constants.heroSize, height: Constants.heroSize)
                .background(copy.iconBackground, in: Circle())
                .accessibilityHidden(true)
                .padding(.bottom, Spacing.sm)
            Text(copy.title)
                .font(AppFonts.title1Emphasized)
                .foregroundStyle(AppColors.Text.primary)
                .multilineTextAlignment(.center)
                .padding(.bottom, Constants.titleSpacing)
            Text(copy.body)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.lg)
        }
    }

    @ViewBuilder private var card: some View {
        if !viewModel.cardActions.isEmpty {
            VStack(spacing: 0) {
                ForEach(viewModel.cardActions, id: \.self) { action in
                    Button { viewModel.perform(action) } label: {
                        FormRow(
                            action.title,
                            titleColor: AppColors.Text.primary.opacity(viewModel.isBusy ? Constants.busyRowOpacity : 1),
                            accessory: action.opensAnotherScreen ? .chevron : .none,
                            showsSeparator: action != viewModel.cardActions.last
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(action.identifier)
                }
            }
            .cardBackground(.raised)
            .disabled(viewModel.isBusy)
            .padding(.bottom, Spacing.xs)
        }
    }

    @ViewBuilder private var footnote: some View {
        if let text = copy.footnote {
            Text(text)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.md)
        }
    }

    private var bottomActions: some View {
        VStack(spacing: 0) {
            if let feedback = viewModel.feedback {
                Text(feedback.message)
                    .font(AppFonts.footnoteEmphasized)
                    .foregroundStyle(AppColors.Text.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, Spacing.sm)
                    .accessibilityIdentifier(UITestIdentifiers.DocumentRecovery.feedback)
            }
            if let action = viewModel.primaryAction {
                PrimaryActionButton(viewModel.isRetrying ? Strings.AppUI.documentRecoveryTrying : action.title) {
                    viewModel.perform(action)
                }
                // Not `.disabled`: that dims the label again and "Trying…" becomes unreadable.
                .allowsHitTesting(!viewModel.isBusy)
                .opacity(viewModel.isBusy ? Constants.busyButtonOpacity : 1)
                .accessibilityIdentifier(action.identifier)
            }
            if let action = viewModel.textAction {
                Button(action.title) { viewModel.perform(action) }
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.accent)
                    .frame(minHeight: Size.touchTarget)
                    .disabled(viewModel.isBusy)
                    .padding(.top, Spacing.xs)
                    .accessibilityIdentifier(action.identifier)
            }
        }
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.xxs)
    }

    @ViewBuilder private var shareSheet: some View {
        if case .newFileSaved(let fileURL) = viewModel.screen {
            ActivityShareSheet(activityItems: [fileURL], isPresented: $viewModel.isSharingFile)
                .frame(width: 0, height: 0)
        }
    }

    #if ALLOW_IAP_BYPASS
    /// Developer builds only: the screen blocks Settings, so simulations end from here.
    @ViewBuilder private var stopSimulationButton: some View {
        if UITestLaunchConfigurator.recoveryCaseName == nil {
            Button(Constants.stopSimulation) {
                Task { await Container.shared.appUIDeps().stopDocumentFailureSimulation() }
            }
            .font(.footnote)
            .padding(.horizontal, Spacing.md)
        }
    }
    #endif

    // MARK: - Private Variables

    @ObservedObject private var viewModel: DocumentRecoveryViewModel

    private var isExportingFile: Binding<Bool> {
        Binding(
            get: { viewModel.exportFileURL != nil },
            set: { if !$0 { viewModel.exportFileURL = nil } }
        )
    }

    private var isConfirmingIncomingFile: Binding<Bool> {
        Binding(
            get: { viewModel.incomingFileURL != nil },
            set: { if !$0 { viewModel.incomingFileURL = nil } }
        )
    }

    private var copy: Copy {
        Copy(viewModel.screen)
    }

    private var keepDocumentType: UTType {
        .document(
            identifier: AutomergeDocumentFileNaming.typeIdentifier(in: .main),
            fileExtension: AutomergeDocumentFileNaming.fileExtension
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let heroSize: CGFloat = 64
        static let heroIconSize: CGFloat = 28
        static let titleSpacing: CGFloat = 6
        static let busyRowOpacity: Double = 0.35
        #if ALLOW_IAP_BYPASS
        static let stopSimulation = "Stop Simulation"
        #endif
        static let busyButtonOpacity: Double = 0.6
    }
}

// MARK: - Copy

private struct Copy {
    let icon: String
    let iconTint: Color
    let iconBackground: Color
    let title: String
    let body: String
    let footnote: String?

    init(_ screen: DocumentRecoveryViewModel.Screen?) {
        switch screen {
        case .newFileSaved:
            icon = Icons.AppUI.documentSaved
            iconTint = AppColors.accent
            iconBackground = AppColors.accentSoft
            title = Strings.AppUI.documentRecoverySavedTitle
            body = Strings.AppUI.documentRecoverySavedBody
            footnote = nil
        case .fileProblem, nil:
            icon = Icons.AppUI.documentProblem
            iconTint = AppColors.Text.secondary
            iconBackground = AppColors.Background.surfaceRaised
            title = Strings.AppUI.documentRecoveryProblemTitle
            body = Strings.AppUI.documentRecoveryProblemBody
            footnote = Strings.AppUI.documentRecoveryProblemFootnote
        }
    }
}

private extension DocumentRecoveryViewModel.Feedback {
    var message: String {
        switch self {
        case .stillCantOpen: Strings.AppUI.documentRecoveryStillCantOpen
        case .actionFailed: Strings.AppUI.documentRecoveryActionFailed
        }
    }
}

private extension DocumentRecoveryViewModel.Action {
    var title: String {
        switch self {
        case .tryAgain: Strings.Common.tryAgain
        case .useLocalStorage: Strings.AppUI.documentRecoveryUseLocal
        case .saveToNewFile: Strings.AppUI.documentRecoverySaveNew
        case .openAnotherFile: Strings.AppUI.documentRecoveryOpenAnother
        case .shareFile: Strings.AppUI.documentRecoveryShareFile
        case .done: Strings.Common.done
        }
    }

    var opensAnotherScreen: Bool {
        switch self {
        case .saveToNewFile, .openAnotherFile: true
        default: false
        }
    }

    var identifier: String {
        switch self {
        case .tryAgain: UITestIdentifiers.DocumentRecovery.tryAgain
        case .useLocalStorage: UITestIdentifiers.DocumentRecovery.useLocalStorage
        case .saveToNewFile: UITestIdentifiers.DocumentRecovery.saveToNewFile
        case .openAnotherFile: UITestIdentifiers.DocumentRecovery.openAnotherFile
        case .shareFile: UITestIdentifiers.DocumentRecovery.shareFile
        case .done: UITestIdentifiers.DocumentRecovery.done
        }
    }
}
