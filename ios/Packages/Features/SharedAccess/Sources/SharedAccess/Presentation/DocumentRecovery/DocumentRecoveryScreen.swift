import Analytics
import Assets
import CoreUI
import StorageApi
import SwiftUI

/// Blocks the app until it has a valid space file: full-screen, with no way to dismiss it.
///
/// The app's root lays it over the tabs, so the file pickers present over it normally.
struct DocumentRecoveryScreen: View {
    // MARK: - Constructors

    init(viewModel: DocumentRecoveryViewModel) {
        _viewModel = State(initialValue: viewModel)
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
        .trackScreen(.documentRecovery)
        .documentBrowserSheet(
            isPresented: $viewModel.isPickingFile,
            type: keepDocumentType,
            confirmation: DocumentOpenConfirmation(
                title: Strings.DocumentRecovery.replaceDataTitle,
                message: Strings.DocumentRecovery.replaceDataMessage,
                cancelTitle: Strings.Common.cancel,
                confirmTitle: Strings.Common.confirm
            ),
            onOpen: viewModel.openPickedFile
        )
        .exportFileSheet(
            item: $viewModel.exportFileURL,
            onExported: viewModel.adoptExportedFile,
            onFailed: viewModel.exportFailed
        )
        .shareFileSheet(fileURL: newFileURL, isPresented: $viewModel.isSharingFile)
        .alert(
            Strings.DocumentRecovery.replaceDataTitle,
            isPresented: isConfirmingIncomingFile
        ) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Common.confirm, role: .destructive) {
                viewModel.openIncomingFile()
            }
            .disabled(viewModel.isBusy)
        } message: {
            Text(Strings.DocumentRecovery.replaceDataMessage)
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            Image(icon: copy.icon)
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
                            title(of: action),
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
                PrimaryActionButton(viewModel.isRetrying ? Strings.DocumentRecovery.trying : title(of: action)) {
                    viewModel.perform(action)
                }
                // Not `.disabled`: that dims the label again and "Trying…" becomes unreadable.
                .allowsHitTesting(!viewModel.isBusy)
                .opacity(viewModel.isBusy ? Constants.busyButtonOpacity : 1)
                .accessibilityIdentifier(action.identifier)
            }
            if let action = viewModel.textAction {
                Button(title(of: action)) { viewModel.perform(action) }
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

    /// The file the user can share after saving a new space; `nil` on the other screens.
    private var newFileURL: URL? {
        if case .newFileSaved(let fileURL) = viewModel.screen { fileURL } else { nil }
    }

    // MARK: - Private Variables

    @State private var viewModel: DocumentRecoveryViewModel

    private var isConfirmingIncomingFile: Binding<Bool> {
        Binding(
            get: { viewModel.incomingFileURL != nil },
            set: { if !$0 { viewModel.incomingFileURL = nil } }
        )
    }

    private var copy: Copy {
        Copy(viewModel.screen)
    }

    private var keepDocumentType: DocumentType {
        DocumentType(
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
        static let busyButtonOpacity: Double = 0.6
    }
}

// MARK: - Private Methods

private extension DocumentRecoveryScreen {
    func title(of action: DocumentRecoveryViewModel.Action) -> String {
        switch action {
        case .tryAgain: Strings.Common.tryAgain
        case .useLocalStorage: Strings.DocumentRecovery.useLocal
        case .saveToNewFile:
            viewModel.storage == .pickedFile ? Strings.DocumentRecovery.saveNewPickedFile : Strings.DocumentRecovery.saveNew
        case .openAnotherFile: Strings.DocumentRecovery.openAnother
        case .shareFile: Strings.DocumentRecovery.shareFile
        case .done: Strings.Common.done
        }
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
            icon = Icons.SharedAccess.documentSaved
            iconTint = AppColors.accent
            iconBackground = AppColors.accentSoft
            title = Strings.DocumentRecovery.savedTitle
            body = Strings.DocumentRecovery.savedBody
            footnote = nil
        case .fileProblem, nil:
            icon = Icons.SharedAccess.documentProblem
            iconTint = AppColors.Text.secondary
            iconBackground = AppColors.Background.surfaceRaised
            title = Strings.DocumentRecovery.problemTitle
            body = Strings.DocumentRecovery.problemBody
            footnote = Strings.DocumentRecovery.problemFootnote
        }
    }
}

private extension DocumentRecoveryViewModel.Feedback {
    var message: String {
        switch self {
        case .stillCantOpen: Strings.DocumentRecovery.stillCantOpen
        case .actionFailed: Strings.DocumentRecovery.actionFailed
        }
    }
}

private extension DocumentRecoveryViewModel.Action {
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
