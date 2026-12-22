import Analytics
import Assets
import CoreUI
import StorageApi
import SwiftUI
import UniformTypeIdentifiers

/// Settings › Shared access (Penpot page "Shared Access", second row): set up sharing, or see the
/// shared space's status, invite people, and stop or leave.
struct SharedAccessScreen: View {
    // MARK: - Constructors

    init(viewModel: SharedAccessViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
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
        .background(AppColors.Background.sheet)
        .accessibilityIdentifier(UITestIdentifiers.SharedAccess.screen)
        .navigationTitle(Strings.SharedAccess.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { viewModel.start() }
        .onDisappear { viewModel.stop() }
        .sheet(isPresented: $viewModel.isShowingShareSpace, onDismiss: viewModel.shareSpaceSheetDidClose) {
            ShareSpaceSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.isConfirmingStop) {
            if let status = viewModel.status {
                LeaveSharedSpaceSheet(status: status, viewModel: viewModel)
            }
        }
        .sheet(isPresented: $viewModel.isPickingFile) {
            DocumentOpenPicker(contentTypes: [keepDocumentType], directoryURL: nil) { url in
                viewModel.openPickedFile(url)
            }
            .ignoresSafeArea()
        }
        .background {
            if let fileURL = viewModel.status?.fileURL {
                ActivityShareSheet(activityItems: [fileURL], isPresented: $viewModel.isSharing)
                    .frame(width: 0, height: 0)
            }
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
        .trackScreen(.sharing)
    }

    private var notSetUpContent: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: Icons.SharedAccess.sharedSpace)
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
                Text(Strings.SharedAccess.notSetUpMessage)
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
                Text(Strings.SharedAccess.joinHint)
                Text(Strings.SharedAccess.requiresICloud)
            }
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.lg)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: SharedAccessViewModel
    @Environment(\.openURL)
    private var openURL

    private var isShowingError: Binding<Bool> {
        Binding(
            // While the Share Space sheet is open, it shows the error itself.
            get: { viewModel.error != nil && !viewModel.isShowingShareSpace },
            set: { if !$0 { viewModel.error = nil } }
        )
    }

    private var keepDocumentType: UTType {
        .document(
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
        section(Strings.SharedAccess.sectionSpace) {
            spaceRows(status)
        }
        card {
            Button { viewModel.isSharing = true } label: {
                FormRow(Strings.SharedAccess.invitePeople, systemImage: Icons.SharedAccess.invitePeople, showsSeparator: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.SharedAccess.invitePeople)
            Button { showInFiles() } label: {
                FormRow(Strings.SharedAccess.showInFiles, systemImage: Icons.SharedAccess.showInFiles)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.SharedAccess.showInFiles)
        }
        footer(Strings.SharedAccess.inviteFooter)
        leaveSection(status)
    }

    /// Owner · You, or Shared by and Your access.
    @ViewBuilder
    func spaceRows(_ status: SharedAccessStatus) -> some View {
        if status.role == .owner {
            FormRow(
                Strings.SharedAccess.owner,
                value: Strings.SharedAccess.you,
                systemImage: Icons.SharedAccess.owner,
                accessory: .none
            )
        } else {
            if let owner = ownerName(status) {
                FormRow(Strings.SharedAccess.sharedBy, value: owner, systemImage: Icons.SharedAccess.owner, accessory: .none, showsSeparator: true)
            }
            FormRow(Strings.SharedAccess.yourAccess, value: Strings.SharedAccess.canEdit, systemImage: Icons.SharedAccess.canEdit, accessory: .none)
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
        status.role == .owner ? Strings.SharedAccess.leaveFooterOwner : Strings.SharedAccess.leaveFooter(status.spaceName)
    }

    func statusCard(_ status: SharedAccessStatus) -> some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: Icons.SharedAccess.sharedSpace)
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
        case .synced(let date):
            guard let date, Date().timeIntervalSince(date) > Constants.justNow else { return Strings.SharedAccess.syncedJustNow }
            return Strings.SharedAccess.synced(RelativeDateTimeFormatter().localizedString(for: date, relativeTo: Date()))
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

    func ownerName(_ status: SharedAccessStatus) -> String? {
        status.ownerName.map { PersonNameComponentsFormatter.localizedString(from: $0, style: .default) }
            .flatMap { $0.isEmpty ? nil : $0 }
    }

    func showInFiles() {
        guard let url = viewModel.filesAppURL else { return }
        openURL(url)
    }
}
