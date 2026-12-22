import Analytics
import Assets
import CoreUI
import SwiftUI

/// Step one of sharing: name the space. Step two is the system share sheet, opened by the screen
/// once this sheet has closed.
struct ShareSpaceSheet: View {
    // MARK: - Constructors

    init(viewModel: SharedAccessViewModel) {
        self.viewModel = viewModel
        _name = State(initialValue: viewModel.defaultFileName)
    }

    // MARK: - UI Structure

    var body: some View {
        ConfirmationSheet(
            heroSystemImage: Icons.SharedAccess.sharedSpace,
            title: Strings.SharedAccess.notSetUpTitle,
            message: Strings.SharedAccess.shareSheetMessage,
            closeLabel: Strings.Common.close,
            closeAccessibilityIdentifier: UITestIdentifiers.SharedAccess.closeSheet,
            primary: ConfirmationAction(
                Strings.SharedAccess.share,
                isEnabled: !viewModel.isWorking,
                isLoading: viewModel.isWorking,
                accessibilityIdentifier: UITestIdentifiers.SharedAccess.share
            ) {
                viewModel.shareSpace(name: trimmedName)
            },
            secondary: ConfirmationAction(
                Strings.SharedAccess.chooseLocation,
                role: .neutral,
                isEnabled: !viewModel.isWorking,
                accessibilityIdentifier: UITestIdentifiers.SharedAccess.chooseLocation
            ) {
                viewModel.chooseAnotherLocation(name: trimmedName)
            },
            fitsContent: true,
            onClose: { viewModel.isShowingShareSpace = false },
            content: { nameField }
        )
        .sheet(isPresented: isExporting) {
            if let fileURL = viewModel.exportFileURL {
                DocumentExportPicker(fileURL: fileURL, onExported: viewModel.adoptExportedFile)
            }
        }
        .alert(
            Strings.SharedAccess.replaceConfirmTitle(viewModel.fileToReplace ?? ""),
            isPresented: isConfirmingReplace
        ) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.SharedAccess.replaceConfirmButton, role: .destructive) {
                viewModel.shareSpace(name: trimmedName, replacingExisting: true)
            }
        } message: {
            Text(Strings.SharedAccess.replaceConfirmMessage)
        }
        .alert(
            Strings.SharedAccess.failedTitle,
            isPresented: isShowingError,
            presenting: viewModel.error
        ) { _ in
            Button(Strings.Common.ok, role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
        .trackScreen(.shareSpace)
    }

    private var nameField: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: Icons.SharedAccess.spaceName)
                .font(.subheadline)
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.iconSize, height: Constants.iconSize)
                .background(AppColors.accentSoft, in: Circle())
                .accessibilityHidden(true)
            Text(Strings.SharedAccess.spaceName)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
            TextField(viewModel.defaultFileName, text: $name)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .multilineTextAlignment(.trailing)
                .submitLabel(.done)
                .accessibilityLabel(Strings.SharedAccess.spaceName)
                .accessibilityIdentifier(UITestIdentifiers.SharedAccess.spaceNameField)
            if !name.isEmpty {
                Button {
                    name = ""
                } label: {
                    Image(systemName: Icons.SharedAccess.clearText)
                        .foregroundStyle(AppColors.Text.tertiary)
                        .frame(minWidth: Size.touchTarget, minHeight: Size.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Strings.Common.clear)
                .accessibilityIdentifier(UITestIdentifiers.SharedAccess.clearName)
            }
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.touchTarget)
    }

    // MARK: - Private Variables

    @ObservedObject private var viewModel: SharedAccessViewModel
    @State private var name: String

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isConfirmingReplace: Binding<Bool> {
        Binding(
            get: { viewModel.fileToReplace != nil },
            set: { if !$0 { viewModel.fileToReplace = nil } }
        )
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { viewModel.error != nil },
            set: { if !$0 { viewModel.error = nil } }
        )
    }

    private var isExporting: Binding<Bool> {
        Binding(
            get: { viewModel.exportFileURL != nil },
            set: { if !$0 { viewModel.exportFileURL = nil } }
        )
    }

    private enum Constants {
        static let iconSize: CGFloat = 30
    }
}

/// Leave Shared Space (owner or participant): this iPhone switches to its own copy, and the file stays
/// in iCloud unchanged. The app can't end other people's access, so the owner's version points to
/// Files for that.
struct LeaveSharedSpaceSheet: View {
    // MARK: - Constructors

    init(
        status: SharedAccessStatus,
        viewModel: SharedAccessViewModel
    ) {
        self.status = status
        self.viewModel = viewModel
    }

    // MARK: - UI Structure

    var body: some View {
        ConfirmationSheet(
            heroSystemImage: Icons.SharedAccess.sharedSpace,
            title: title,
            message: message,
            closeLabel: Strings.Common.close,
            closeAccessibilityIdentifier: UITestIdentifiers.SharedAccess.closeSheet,
            primary: ConfirmationAction(
                Strings.SharedAccess.leaveButton,
                role: .destructive,
                isEnabled: !viewModel.isWorking,
                isLoading: viewModel.isWorking,
                accessibilityIdentifier: UITestIdentifiers.SharedAccess.confirmStop
            ) {
                viewModel.stopUsingSharedSpace()
            },
            secondary: status.role == .owner ? showInFilesAction : nil,
            fitsContent: true,
            onClose: { viewModel.isConfirmingStop = false },
            content: { EmptyView() }
        )
    }

    // MARK: - Private Variables

    @ObservedObject private var viewModel: SharedAccessViewModel
    @Environment(\.openURL)
    private var openURL
    private let status: SharedAccessStatus

    private var title: String {
        Strings.SharedAccess.leaveConfirmTitle(status.spaceName)
    }

    /// The owner's version says the people invited keep editing: only the owner can remove that
    /// access, in Files (Show in Files).
    private var message: String {
        status.role == .owner
            ? Strings.SharedAccess.leaveConfirmMessageOwner(status.spaceName)
            : Strings.SharedAccess.leaveConfirmMessage(status.spaceName)
    }

    private var showInFilesAction: ConfirmationAction {
        ConfirmationAction(
            Strings.SharedAccess.showInFiles,
            role: .neutral,
            isEnabled: !viewModel.isWorking,
            accessibilityIdentifier: UITestIdentifiers.SharedAccess.confirmShowInFiles
        ) {
            viewModel.isConfirmingStop = false
            if let url = viewModel.filesAppURL { openURL(url) }
        }
    }
}
