import Analytics
import Assets
import CoreUI
import StorageApi
import SwiftUI

/// Settings › Shared access (Penpot page "Shared Access", second row): set up sharing, or see the
/// shared space's status, invite people, and stop or leave.
struct SharedAccessScreen: View {
    // MARK: - Constructors

    init(viewModel: SharedAccessViewModel) {
        _viewModel = State(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if let status = viewModel.status {
                    activeContent(status)
                } else {
                    notSetUpContent
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .sheetBackground()
        .accessibilityIdentifier(UITestIdentifiers.SharedAccess.screen)
        .navigationTitle(Strings.SharedAccess.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.start() }
        .sheet(isPresented: $viewModel.isShowingShareSpace, onDismiss: viewModel.shareSpaceSheetDidClose) {
            ShareSpaceSheet(viewModel: viewModel)
                .sheetEdgeBackground()
        }
        .sheet(isPresented: $viewModel.isConfirmingStop) {
            if let status = viewModel.status {
                LeaveSharedSpaceSheet(status: status, viewModel: viewModel)
                    .sheetEdgeBackground()
            }
        }
        .openDocumentSheet(isPresented: $viewModel.isPickingFile, type: keepDocumentType) { url in
            viewModel.openPickedFile(url)
        }
        .shareFileSheet(fileURL: viewModel.status?.fileURL, isPresented: $viewModel.isSharing)
        .alert(
            Strings.SharedAccess.failedTitle,
            isPresented: isShowingError,
            presenting: viewModel.error
        ) { _ in
            Button(Strings.Common.ok, role: .cancel) {}
        } message: { error in
            Text(error.message)
        }
        .trackScreen(.sharing)
    }

    private var notSetUpContent: some View {
        VStack(spacing: Spacing.md) {
            Image(icon: Icons.SharedAccess.sharedSpace)
                .font(.title)
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.heroSize, height: Constants.heroSize)
                .background(AppColors.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: Spacing.xs) {
                Text(Strings.SharedAccess.notSetUpTitle)
                    .font(AppFonts.title1Emphasized)
                    .foregroundStyle(AppColors.Text.primary)
                    .accessibilityAddTraits(.isHeader)
                Text(isPickedFile ? Strings.SharedAccess.PickedFile.notSetUpMessage : Strings.SharedAccess.notSetUpMessage)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            .multilineTextAlignment(.center)
            VStack(spacing: Spacing.xs) {
                PrimaryActionButton(Strings.SharedAccess.shareSpace) {
                    viewModel.isShowingShareSpace = true
                }
                .accessibilityIdentifier(UITestIdentifiers.SharedAccess.shareSpace)
                Button {
                    viewModel.joinSpace()
                } label: {
                    Text(Strings.SharedAccess.joinSpace)
                        .font(AppFonts.headline)
                        .foregroundStyle(AppColors.accent)
                        .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(UITestIdentifiers.SharedAccess.joinSpace)
            }
            VStack(spacing: Spacing.xs) {
                Text(isPickedFile ? Strings.SharedAccess.PickedFile.joinHint : Strings.SharedAccess.joinHint)
                Text(isPickedFile ? Strings.SharedAccess.PickedFile.requiresStorageApp : Strings.SharedAccess.requiresICloud)
            }
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.lg)
    }

    // MARK: - Private Variables

    @State private var viewModel: SharedAccessViewModel
    @Environment(\.openURL)
    private var openURL

    private var isShowingError: Binding<Bool> {
        Binding(
            // While the Share Space sheet is open, it shows the error itself.
            get: { viewModel.error != nil && !viewModel.isShowingShareSpace },
            set: { if !$0 { viewModel.error = nil } }
        )
    }

    private var isPickedFile: Bool { viewModel.storage == .pickedFile }

    private var keepDocumentType: DocumentType {
        DocumentType(
            identifier: AutomergeDocumentFileNaming.typeIdentifier(in: .main),
            fileExtension: AutomergeDocumentFileNaming.fileExtension
        )
    }

    private enum Constants {
        static let heroSize: CGFloat = 64
        static let statusIconSize: CGFloat = 44
        static let justNow: TimeInterval = 60
    }
}

// MARK: - Private Methods

private extension SharedAccessScreen {
    @ViewBuilder
    func activeContent(_ status: SharedAccessStatus) -> some View {
        statusCard(status)
            .padding(.bottom, Spacing.md)
        if isPickedFile {
            footer(Strings.SharedAccess.PickedFile.inviteFooter)
        } else {
            iCloudSections(status)
        }
        leaveSection(status)
    }

    /// Who owns the space, and the ways into the share sheet and Files.
    @ViewBuilder
    func iCloudSections(_ status: SharedAccessStatus) -> some View {
        section(Strings.SharedAccess.sectionSpace) {
            spaceRows(status)
        }
        card {
            Button { viewModel.isSharing = true } label: {
                FormRow(Strings.SharedAccess.invitePeople, icon: Icons.SharedAccess.invitePeople, showsSeparator: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.SharedAccess.invitePeople)
            Button { showInFiles() } label: {
                FormRow(Strings.SharedAccess.showInFiles, icon: Icons.SharedAccess.showInFiles)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.SharedAccess.showInFiles)
        }
        footer(Strings.SharedAccess.inviteFooter)
    }

    /// Owner · You, or Shared by and Your access.
    @ViewBuilder
    func spaceRows(_ status: SharedAccessStatus) -> some View {
        if status.role == .owner {
            FormRow(
                Strings.SharedAccess.owner,
                value: Strings.SharedAccess.you,
                icon: Icons.SharedAccess.owner,
                accessory: .none
            )
        } else {
            if let owner = status.ownerName?.displayName {
                FormRow(Strings.SharedAccess.sharedBy, value: owner, icon: Icons.SharedAccess.owner, accessory: .none, showsSeparator: true)
            }
            FormRow(Strings.SharedAccess.yourAccess, value: Strings.SharedAccess.canEdit, icon: Icons.SharedAccess.canEdit, accessory: .none)
        }
    }

    /// Leave Shared Space, for the owner and for a participant.
    @ViewBuilder
    func leaveSection(_ status: SharedAccessStatus) -> some View {
        card {
            Button { viewModel.isConfirmingStop = true } label: {
                FormRow(Strings.SharedAccess.leave, titleColor: AppColors.Money.negative, accessory: .none)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isWorking)
            .accessibilityIdentifier(UITestIdentifiers.SharedAccess.leave)
        }
        .padding(.top, Spacing.sm)
        footer(leaveFooter(status))
    }

    func leaveFooter(_ status: SharedAccessStatus) -> String {
        switch viewModel.storage {
        case .pickedFile:
            Strings.SharedAccess.PickedFile.leaveFooter(status.spaceName)
        case .iCloudDrive:
            status.role == .owner ? Strings.SharedAccess.leaveFooterOwner : Strings.SharedAccess.leaveFooter(status.spaceName)
        }
    }

    func statusCard(_ status: SharedAccessStatus) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(icon: Icons.SharedAccess.sharedSpace)
                .font(.title3)
                .foregroundStyle(AppColors.accent)
                .frame(width: Constants.statusIconSize, height: Constants.statusIconSize)
                .background(AppColors.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(status.spaceName)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.Text.primary)
                Text(syncText)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.md)
        .cardBackground(.raised)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.SharedAccess.statusCard)
    }

    var syncText: String {
        switch viewModel.syncLine {
        case .syncing:
            return Strings.SharedAccess.syncing
        case .offline:
            return Strings.SharedAccess.offline
        case .notWritten:
            return Strings.SharedAccess.PickedFile.notWritten
        case .synced(let date):
            guard let date, Date().timeIntervalSince(date) > Constants.justNow else { return Strings.SharedAccess.syncedJustNow }
            return Strings.SharedAccess.synced(date.formatted(.relative(presentation: .numeric, unitsStyle: .wide).locale(.app)))
        }
    }

    func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(title)
            card(content: content)
        }
        .padding(.bottom, Spacing.md)
    }

    func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .cardBackground(.raised)
    }

    func footer(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.sm)
    }

    func showInFiles() {
        guard let url = viewModel.filesAppURL else { return }
        openURL(url)
    }
}
