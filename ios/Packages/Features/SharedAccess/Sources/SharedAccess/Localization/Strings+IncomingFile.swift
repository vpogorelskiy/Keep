import Assets
import Foundation

public extension Strings {
    /// The sheets for `.keep` files opened from outside the app (Penpot page "Shared Access").
    enum IncomingFile {
        // MARK: - Join / Use on This iPhone

        public static func joinTitle(_ space: String) -> String {
            format("sharedaccess.incoming.join.title", "Join “%@”?", space)
        }

        public static func joinMessage(owner: String) -> String {
            format("sharedaccess.incoming.join.message", "%@ shared this space with you. Everyone edits the same data, and changes sync through iCloud.", owner)
        }

        public static let joinMessageNoOwner = String(
            localized: "sharedaccess.incoming.join.message_no_owner",
            defaultValue: "This space was shared with you. Everyone edits the same data, and changes sync through iCloud.",
            bundle: .module
        )

        public static let join = String(localized: "sharedaccess.incoming.join.button", defaultValue: "Join", bundle: .module)

        public static func useOnIPhoneTitle(_ space: String) -> String {
            format("sharedaccess.incoming.use_on_iphone.title", "Use “%@” on This iPhone?", space)
        }

        public static let useOnIPhoneMessage = String(
            localized: "sharedaccess.incoming.use_on_iphone.message",
            defaultValue: "You own this shared space. This iPhone will switch to it instead of its own data.",
            bundle: .module
        )

        public static let useOnIPhone = String(
            localized: "sharedaccess.incoming.use_on_iphone.button",
            defaultValue: "Use on This iPhone",
            bundle: .module
        )

        // MARK: - Use This File

        public static func useFileTitle(_ space: String) -> String {
            format("sharedaccess.incoming.use_file.title", "Use “%@”?", space)
        }

        public static let useFileMessage = String(
            localized: "sharedaccess.incoming.use_file.message",
            defaultValue: "This file is in your iCloud Drive and isn’t shared yet. This iPhone will switch to it instead of its own data, and you can invite people next.",
            bundle: .module
        )

        public static let useFile = String(localized: "sharedaccess.incoming.use_file.button", defaultValue: "Use This File", bundle: .module)

        // MARK: - Switch

        public static func switchTitle(_ space: String) -> String {
            format("sharedaccess.incoming.switch.title", "Switch to “%@”?", space)
        }

        public static func switchMessage(current: String) -> String {
            format("sharedaccess.incoming.switch.message", "“%@” stays in iCloud. You can switch back any time from Shared access.", current)
        }

        public static let switchButton = String(localized: "sharedaccess.incoming.switch.button", defaultValue: "Switch", bundle: .module)

        // MARK: - Open a Copy

        public static func copyTitle(_ space: String) -> String {
            format("sharedaccess.incoming.copy.title", "Open a Copy of “%@”?", space)
        }

        public static let copyMessage = String(
            localized: "sharedaccess.incoming.copy.message",
            defaultValue: "This file is a copy, so it won’t stay in sync with the person who sent it. To edit together, ask them to invite you.",
            bundle: .module
        )

        public static func copyMessageLeaving(_ sharedSpace: String) -> String {
            format(
                "sharedaccess.incoming.copy.message_leaving",
                "This file is a copy, so it won’t stay in sync with the person who sent it. This iPhone stops using the shared space “%@”.",
                sharedSpace
            )
        }

        public static let replaceWithCopy = String(
            localized: "sharedaccess.incoming.copy.button",
            defaultValue: "Replace with Copy",
            bundle: .module
        )

        // MARK: - View only share

        public static func viewOnlyTitle(_ space: String) -> String {
            format("sharedaccess.incoming.view_only.title", "“%@” Is View Only", space)
        }

        public static func viewOnlyMessage(owner: String) -> String {
            format(
                "sharedaccess.incoming.view_only.message",
                "%1$@ shared it as View only. {appName} can’t join it, because everyone in a shared space edits it. Ask %1$@ for “Can make changes”, or open a copy that won’t sync.",
                owner
            )
        }

        public static let viewOnlyMessageNoOwner = String(
            localized: "sharedaccess.incoming.view_only.message_no_owner",
            defaultValue: "It was shared as View only. {appName} can’t join it, because everyone in a shared space edits it. Ask the owner for “Can make changes”, or open a copy that won’t sync.",
            bundle: .module
        ).resolvingAppName()

        public static let openCopy = String(localized: "sharedaccess.incoming.view_only.button", defaultValue: "Open a Copy", bundle: .module)

        // MARK: - Downloading, errors

        public static func downloadingTitle(_ space: String) -> String {
            format("sharedaccess.incoming.downloading.title", "Downloading “%@”…", space)
        }

        public static let downloadingMessage = String(
            localized: "sharedaccess.incoming.downloading.message",
            defaultValue: "{appName} opens it as soon as iCloud finishes the download. Your data on this iPhone hasn’t changed.",
            bundle: .module
        ).resolvingAppName()

        public static func unreadableTitle(_ space: String) -> String {
            format("sharedaccess.incoming.unreadable.title", "Couldn’t Open “%@”", space)
        }

        public static let unreadableMessage = String(
            localized: "sharedaccess.incoming.unreadable.message",
            defaultValue: "The file is damaged or isn’t a {appName} space. Your data on this iPhone hasn’t changed.",
            bundle: .module
        ).resolvingAppName()

        public static let updateTitle = String(
            localized: "sharedaccess.incoming.update.title",
            defaultValue: "Update {appName} to Open This Space",
            bundle: .module
        ).resolvingAppName()

        public static func updateMessage(_ space: String) -> String {
            format(
                "sharedaccess.incoming.update.message",
                "“%@” was saved by a newer version of {appName}. Update the app, then open the file again. Your data on this iPhone hasn’t changed.",
                space
            )
        }

        public static let openAppStore = String(
            localized: "sharedaccess.incoming.update.open_app_store",
            defaultValue: "Open App Store",
            bundle: .module
        )

        public static let notNow = String(localized: "sharedaccess.incoming.not_now", defaultValue: "Not Now", bundle: .module)

        // MARK: - Invite People offer

        public static func inviteOfferTitle(_ space: String) -> String {
            format("sharedaccess.incoming.invite_offer.title", "Invite People to “%@”?", space)
        }

        public static func inviteOfferMessage(_ space: String) -> String {
            format(
                "sharedaccess.incoming.invite_offer.message",
                "This iPhone now uses “%@”. Share it so others can edit it with you. Choose Collaborate and keep “Can make changes”.",
                space
            )
        }

        public static let invitePeople = String(
            localized: "sharedaccess.incoming.invite_offer.button",
            defaultValue: "Invite People",
            bundle: .module
        )

        // MARK: - Details

        public static let sharedBy = String(localized: "sharedaccess.incoming.detail.shared_by", defaultValue: "Shared by", bundle: .module)
        public static let owner = String(localized: "sharedaccess.incoming.detail.owner", defaultValue: "Owner", bundle: .module)
        public static let you = String(localized: "sharedaccess.incoming.detail.you", defaultValue: "You", bundle: .module)
        public static let yourAccess = String(localized: "sharedaccess.incoming.detail.your_access", defaultValue: "Your access", bundle: .module)
        public static let canEdit = String(localized: "sharedaccess.incoming.detail.can_edit", defaultValue: "Can edit", bundle: .module)
        public static let viewOnly = String(localized: "sharedaccess.incoming.detail.view_only", defaultValue: "View only", bundle: .module)
        public static let lastChange = String(localized: "sharedaccess.incoming.detail.last_change", defaultValue: "Last change", bundle: .module)
        public static let location = String(localized: "sharedaccess.incoming.detail.location", defaultValue: "Location", bundle: .module)
        public static let iCloudDrive = String(localized: "sharedaccess.incoming.detail.icloud_drive", defaultValue: "iCloud Drive", bundle: .module)

        public static let currentSpace = String(
            localized: "sharedaccess.incoming.detail.current_space",
            defaultValue: "Current space",
            bundle: .module
        )

        public static let replacesData = String(
            localized: "sharedaccess.incoming.detail.replaces_data",
            defaultValue: "Replaces data on this iPhone",
            bundle: .module
        )

        public static func replacesCounts(transactions: Int, accounts: Int) -> String {
            String(
                format: String(
                    localized: "sharedaccess.incoming.detail.replaces_counts",
                    defaultValue: "Transactions: %1$lld · Accounts: %2$lld",
                    bundle: .module
                ),
                transactions,
                accounts
            )
        }

        public static func leaves(_ sharedSpace: String) -> String {
            format("sharedaccess.incoming.detail.leaves", "Leaves “%@”", sharedSpace)
        }

        public static let leavesDetail = String(
            localized: "sharedaccess.incoming.detail.leaves_detail",
            defaultValue: "It stays in iCloud for everyone else",
            bundle: .module
        )

        // MARK: - A picked file

        /// The texts where a shared space is a file in another app's storage (Android).
        public enum PickedFile {
            public static let joinMessage = String(
                localized: "sharedaccess.incoming.picked_file.join.message",
                defaultValue: "Everyone who uses this file edits the same data, and changes sync automatically.",
                bundle: .module
            )

            public static func switchMessage(current: String) -> String {
                format(
                    "sharedaccess.incoming.picked_file.switch.message",
                    "The file “%@” stays where it is. You can switch back any time from Shared access.",
                    current
                )
            }

            public static let viewOnlyMessage = String(
                localized: "sharedaccess.incoming.picked_file.view_only.message",
                defaultValue: "You can only view this file. {appName} can’t join it, because everyone in a shared space edits it. Ask the owner to let you edit, or open a copy that won’t sync.",
                bundle: .module
            ).resolvingAppName()

            public static let downloadingMessage = String(
                localized: "sharedaccess.incoming.picked_file.downloading.message",
                defaultValue: "{appName} opens it as soon as the download finishes. Your data on this device hasn’t changed.",
                bundle: .module
            ).resolvingAppName()

            public static let unreadableMessage = String(
                localized: "sharedaccess.incoming.picked_file.unreadable.message",
                defaultValue: "The file is damaged or isn’t a {appName} space. Your data on this device hasn’t changed.",
                bundle: .module
            ).resolvingAppName()

            public static func updateMessage(_ space: String) -> String {
                format(
                    "sharedaccess.incoming.picked_file.update.message",
                    "“%@” was saved by a newer version of {appName}. Update the app, then open the file again. Your data on this device hasn’t changed.",
                    space
                )
            }

            public static let openStore = String(
                localized: "sharedaccess.incoming.picked_file.update.open_store",
                defaultValue: "Open Google Play",
                bundle: .module
            )

            public static let replacesData = String(
                localized: "sharedaccess.incoming.picked_file.detail.replaces_data",
                defaultValue: "Replaces data on this device",
                bundle: .module
            )
        }
    }
}

// MARK: - Private Methods

private func format(_ key: StaticString, _ defaultValue: String.LocalizationValue, _ arguments: CVarArg...) -> String {
    String(format: String(localized: key, defaultValue: defaultValue, bundle: .module).resolvingAppName(), arguments: arguments)
}
