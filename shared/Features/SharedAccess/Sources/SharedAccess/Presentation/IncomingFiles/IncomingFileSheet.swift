import Analytics
import Assets
import CoreUI
import CoreUtilities
import SwiftUI

/// One sheet per incoming-file case (Penpot page "Shared Access", first row). Presented by
/// `MainTabView` as `SheetDestination.incomingFile` while `IncomingFileCoordinator` has a state.
struct IncomingFileSheet: View {
    // MARK: - Constructors

    init(coordinator: IncomingFileCoordinator) {
        self.coordinator = coordinator
    }

    // MARK: - UI Structure

    var body: some View {
        content
            .presentationDragIndicator(.hidden)
            .shareFileSheet(fileURL: inviteFileURL, isPresented: $isSharing)
            .onChange(of: isSharing) { wasSharing, isSharing in
                // The share sheet closed: the Invite People offer is done.
                if wasSharing, !isSharing { coordinator.perform(.confirm) }
            }
            .trackScreen(.incomingFile)
    }

    /// The space file the Invite People offer shares; `nil` in the other cases.
    private var inviteFileURL: URL? {
        if case .inviteOffer(_, let fileURL)? = coordinator.state { fileURL } else { nil }
    }

    @ViewBuilder private var content: some View {
        switch coordinator.state {
        case .downloading(let spaceName)?:
            sheet(
                hero: Icons.SharedAccess.downloading,
                title: Strings.IncomingFile.downloadingTitle(spaceName),
                message: isPickedFile ? Strings.IncomingFile.PickedFile.downloadingMessage : Strings.IncomingFile.downloadingMessage,
                primary: nil,
                secondary: action(Strings.Common.cancel, role: .neutral) { coordinator.perform(.dismiss) }
            )
        case .decision(let decision)?:
            decisionSheet(decision)
        case .inviteOffer(let spaceName, _)?:
            sheet(
                hero: Icons.SharedAccess.sharedSpace,
                title: Strings.IncomingFile.inviteOfferTitle(spaceName),
                message: Strings.IncomingFile.inviteOfferMessage(spaceName),
                primary: action(Strings.IncomingFile.invitePeople) { isSharing = true },
                secondary: action(Strings.IncomingFile.notNow, role: .neutral) { coordinator.perform(.confirm) }
            )
        case nil:
            Color.clear
        }
    }

    // MARK: - Private Variables

    private let coordinator: IncomingFileCoordinator
    @State private var isSharing = false
    @Environment(\.openURL)
    private var openURL

    private var isPickedFile: Bool { coordinator.storage == .pickedFile }
}

// MARK: - Private Methods

private extension IncomingFileSheet {
    @ViewBuilder
    func decisionSheet(_ decision: IncomingFileCase) -> some View {
        switch decision {
        case .join, .useSharedAsOwner, .switchShared, .viewOnlyShare:
            sharedFileSheet(decision)
        case .useOwnFile, .copy:
            fileSheet(decision)
        case .unreadable(let spaceName):
            sheet(
                hero: Icons.SharedAccess.unreadable,
                title: Strings.IncomingFile.unreadableTitle(spaceName),
                message: isPickedFile ? Strings.IncomingFile.PickedFile.unreadableMessage : Strings.IncomingFile.unreadableMessage,
                primary: action(Strings.Common.ok) { coordinator.perform(.dismiss) }
            )
        case .newerFormat(let spaceName):
            sheet(
                hero: Icons.SharedAccess.updateApp,
                title: Strings.IncomingFile.updateTitle,
                message: isPickedFile
                    ? Strings.IncomingFile.PickedFile.updateMessage(spaceName)
                    : Strings.IncomingFile.updateMessage(spaceName),
                primary: action(isPickedFile ? Strings.IncomingFile.PickedFile.openStore : Strings.IncomingFile.openAppStore) {
                    openURL(coordinator.appStoreURL)
                    coordinator.perform(.dismiss)
                },
                secondary: action(Strings.IncomingFile.notNow, role: .neutral) { coordinator.perform(.dismiss) }
            )
        case .alreadyActive:
            Color.clear
        }
    }

    /// Join, Use on This iPhone, Switch, View only share.
    @ViewBuilder
    func sharedFileSheet(_ decision: IncomingFileCase) -> some View {
        switch decision {
        case let .useSharedAsOwner(space, impact):
            sheet(
                hero: Icons.SharedAccess.sharedSpace,
                title: Strings.IncomingFile.useOnIPhoneTitle(space.name),
                message: Strings.IncomingFile.useOnIPhoneMessage,
                details: [
                    ConfirmationDetail(icon: Icons.SharedAccess.owner, title: Strings.IncomingFile.owner, value: Strings.IncomingFile.you),
                    lastChangeDetail(space),
                    replacesDetail(impact)
                ].compactMap { $0 },
                primary: action(Strings.IncomingFile.useOnIPhone) { coordinator.perform(.confirm) }
            )
        case let .join(space, impact):
            sheet(
                hero: Icons.SharedAccess.sharedSpace,
                title: Strings.IncomingFile.joinTitle(space.name),
                message: joinMessage(space),
                details: [sharedByDetail(space), accessDetail(viewOnly: false), replacesDetail(impact)].compactMap { $0 },
                primary: action(Strings.IncomingFile.join) { coordinator.perform(.confirm) }
            )
        case let .switchShared(space, current):
            sheet(
                hero: Icons.SharedAccess.switchSpace,
                title: Strings.IncomingFile.switchTitle(space.name),
                message: isPickedFile
                    ? Strings.IncomingFile.PickedFile.switchMessage(current: current)
                    : Strings.IncomingFile.switchMessage(current: current),
                details: [
                    ConfirmationDetail(icon: Icons.SharedAccess.sharedSpace, title: Strings.IncomingFile.currentSpace, value: current),
                    sharedByDetail(space),
                    accessDetail(viewOnly: false)
                ].compactMap { $0 },
                primary: action(Strings.IncomingFile.switchButton) { coordinator.perform(.confirm) }
            )
        case let .viewOnlyShare(space, impact):
            viewOnlySheet(space, impact: impact)
        default:
            Color.clear
        }
    }

    /// Someone else's View only share: only a copy is possible.
    func viewOnlySheet(_ space: IncomingSpace, impact: LocalDataImpact?) -> some View {
        sheet(
            hero: Icons.SharedAccess.viewOnly,
            title: Strings.IncomingFile.viewOnlyTitle(space.name),
            message: viewOnlyMessage(space),
            details: [sharedByDetail(space), accessDetail(viewOnly: true), replacesDetail(impact)].compactMap { $0 },
            primary: action(Strings.IncomingFile.openCopy, role: .destructive) { coordinator.perform(.openCopy) }
        )
    }

    /// Use This File, Open a Copy.
    @ViewBuilder
    func fileSheet(_ decision: IncomingFileCase) -> some View {
        switch decision {
        case let .useOwnFile(space, impact):
            sheet(
                hero: Icons.SharedAccess.ownFile,
                title: Strings.IncomingFile.useFileTitle(space.name),
                message: Strings.IncomingFile.useFileMessage,
                details: [
                    ConfirmationDetail(icon: Icons.SharedAccess.iCloud, title: Strings.IncomingFile.location, value: Strings.IncomingFile.iCloudDrive),
                    lastChangeDetail(space),
                    replacesDetail(impact)
                ].compactMap { $0 },
                primary: action(Strings.IncomingFile.useFile) { coordinator.perform(.confirm) }
            )
        case let .copy(space, impact, leaving):
            sheet(
                hero: Icons.SharedAccess.copy,
                title: Strings.IncomingFile.copyTitle(space.name),
                message: leaving.map(Strings.IncomingFile.copyMessageLeaving) ?? Strings.IncomingFile.copyMessage,
                details: [leavingDetail(leaving), replacesDetail(impact)].compactMap { $0 },
                primary: action(Strings.IncomingFile.replaceWithCopy, role: .destructive) { coordinator.perform(.confirm) }
            )
        default:
            Color.clear
        }
    }

    /// A sheet with a details card.
    func sheet(
        hero: String,
        title: String,
        message: String,
        details: [ConfirmationDetail],
        primary: ConfirmationAction?,
        secondary: ConfirmationAction? = nil
    ) -> some View {
        ConfirmationSheet(
            heroSystemImage: hero,
            title: title,
            message: message,
            closeLabel: Strings.Common.close,
            closeAccessibilityIdentifier: UITestIdentifiers.IncomingFile.close,
            primary: primary,
            secondary: secondary,
            fitsContent: true,
            onClose: { coordinator.perform(.dismiss) },
            content: { ConfirmationDetailsList(details: details) }
        )
    }

    /// A sheet without a card.
    func sheet(
        hero: String,
        title: String,
        message: String,
        primary: ConfirmationAction?,
        secondary: ConfirmationAction? = nil
    ) -> some View {
        ConfirmationSheet(
            heroSystemImage: hero,
            title: title,
            message: message,
            closeLabel: Strings.Common.close,
            closeAccessibilityIdentifier: UITestIdentifiers.IncomingFile.close,
            primary: primary,
            secondary: secondary,
            fitsContent: true,
            onClose: { coordinator.perform(.dismiss) },
            content: { EmptyView() }
        )
    }

    func action(
        _ title: String,
        role: PrimaryActionButton.Role = .standard,
        handler: @escaping () -> Void
    ) -> ConfirmationAction {
        let isPrimary = role != .neutral
        return ConfirmationAction(
            title,
            role: role,
            accessibilityIdentifier: isPrimary ? UITestIdentifiers.IncomingFile.primary : UITestIdentifiers.IncomingFile.secondary,
            handler: handler
        )
    }

    func joinMessage(_ space: IncomingSpace) -> String {
        if isPickedFile { return Strings.IncomingFile.PickedFile.joinMessage }
        return space.ownerName?.displayName.map { Strings.IncomingFile.joinMessage(owner: $0) }
            ?? Strings.IncomingFile.joinMessageNoOwner
    }

    func viewOnlyMessage(_ space: IncomingSpace) -> String {
        if isPickedFile { return Strings.IncomingFile.PickedFile.viewOnlyMessage }
        return space.ownerName?.displayName.map { Strings.IncomingFile.viewOnlyMessage(owner: $0) }
            ?? Strings.IncomingFile.viewOnlyMessageNoOwner
    }

    func sharedByDetail(_ space: IncomingSpace) -> ConfirmationDetail? {
        space.ownerName?.displayName.map {
            ConfirmationDetail(icon: Icons.SharedAccess.owner, title: Strings.IncomingFile.sharedBy, value: $0)
        }
    }

    func accessDetail(viewOnly: Bool) -> ConfirmationDetail {
        ConfirmationDetail(
            icon: viewOnly ? Icons.SharedAccess.viewOnly : Icons.SharedAccess.canEdit,
            title: Strings.IncomingFile.yourAccess,
            value: viewOnly ? Strings.IncomingFile.viewOnly : Strings.IncomingFile.canEdit
        )
    }

    func replacesDetail(_ impact: LocalDataImpact?) -> ConfirmationDetail? {
        impact.map { impact in
            // Unknown counts still warn, just without numbers.
            let counts = impact.transactions.flatMap { transactions in
                impact.accounts.map { Strings.IncomingFile.replacesCounts(transactions: transactions, accounts: $0) }
            }
            return ConfirmationDetail(
                icon: Icons.SharedAccess.replacesData,
                title: isPickedFile ? Strings.IncomingFile.PickedFile.replacesData : Strings.IncomingFile.replacesData,
                subtitle: counts,
                isWarning: true
            )
        }
    }

    func leavingDetail(_ sharedSpace: String?) -> ConfirmationDetail? {
        sharedSpace.map {
            ConfirmationDetail(
                icon: Icons.SharedAccess.iCloud,
                title: Strings.IncomingFile.leaves($0),
                subtitle: Strings.IncomingFile.leavesDetail
            )
        }
    }

    func lastChangeDetail(_ space: IncomingSpace) -> ConfirmationDetail? {
        space.modificationDate.map {
            ConfirmationDetail(
                icon: Icons.SharedAccess.lastChange,
                title: Strings.IncomingFile.lastChange,
                value: $0.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(.app))
            )
        }
    }
}
