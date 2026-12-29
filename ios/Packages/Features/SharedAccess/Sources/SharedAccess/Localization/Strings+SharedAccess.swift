import Assets
import Foundation

public extension Strings {
    /// Settings › Shared access and its sheets (Penpot page "Shared Access", second row).
    enum SharedAccess {
        // MARK: - Title

        public static let title = String(localized: "sharedaccess.screen.title", defaultValue: "Shared Access", bundle: .module)

        // MARK: - Not set up

        public static let notSetUpTitle = String(
            localized: "sharedaccess.screen.not_set_up.title",
            defaultValue: "Share Your Space",
            bundle: .module
        )

        public static let notSetUpMessage = String(
            localized: "sharedaccess.screen.not_set_up.message",
            defaultValue: "Your expenses and accounts move to iCloud Drive as a shared space. Everyone you invite edits the same data, and changes sync automatically.",
            bundle: .module
        )

        public static let shareSpace = String(
            localized: "sharedaccess.screen.share_space",
            defaultValue: "Share Space…",
            bundle: .module
        )

        public static let joinSpace = String(
            localized: "sharedaccess.screen.join_space",
            defaultValue: "Join a Shared Space…",
            bundle: .module
        )

        /// Footnote under Join a Shared Space…: the invited space is in the picker's Shared tab, not in the app's folder.
        public static let joinHint = String(
            localized: "sharedaccess.screen.join_hint",
            defaultValue: "Invited to a space? In the file picker, look under Shared or Recents.",
            bundle: .module
        )

        public static let requiresICloud = String(
            localized: "sharedaccess.screen.requires_icloud",
            defaultValue: "Requires iCloud Drive.",
            bundle: .module
        )

        // MARK: - Share Space sheet

        public static let shareSheetMessage = String(
            localized: "sharedaccess.screen.share_sheet.message",
            defaultValue: "{appName} saves your space in its iCloud Drive folder. Next, choose Collaborate and keep “Can make changes”. Send Copy makes a copy that won’t sync.",
            bundle: .module
        ).resolvingAppName()

        public static let spaceName = String(
            localized: "sharedaccess.screen.space_name",
            defaultValue: "File name",
            bundle: .module
        )

        public static let share = String(localized: "sharedaccess.screen.share", defaultValue: "Share", bundle: .module)

        public static let chooseLocation = String(
            localized: "sharedaccess.screen.choose_location",
            defaultValue: "Choose Another Location…",
            bundle: .module
        )

        // MARK: - Active

        public static let syncedJustNow = String(
            localized: "sharedaccess.screen.synced_just_now",
            defaultValue: "Synced just now",
            bundle: .module
        )

        public static func synced(_ relativeTime: String) -> String {
            String(
                format: String(localized: "sharedaccess.screen.synced", defaultValue: "Synced %@", bundle: .module),
                relativeTime
            )
        }

        public static let syncing = String(localized: "sharedaccess.screen.syncing", defaultValue: "Syncing…", bundle: .module)

        public static let offline = String(
            localized: "sharedaccess.screen.offline",
            defaultValue: "Offline, changes will sync later",
            bundle: .module
        )

        public static let sectionSpace = String(
            localized: "sharedaccess.screen.section_space",
            defaultValue: "Space",
            bundle: .module
        )

        public static let owner = String(localized: "sharedaccess.screen.owner", defaultValue: "Owner", bundle: .module)
        public static let you = String(localized: "sharedaccess.screen.you", defaultValue: "You", bundle: .module)
        public static let sharedBy = String(localized: "sharedaccess.screen.shared_by", defaultValue: "Shared by", bundle: .module)
        public static let yourAccess = String(localized: "sharedaccess.screen.your_access", defaultValue: "Your access", bundle: .module)
        public static let canEdit = String(localized: "sharedaccess.screen.can_edit", defaultValue: "Can edit", bundle: .module)

        public static let invitePeople = String(
            localized: "sharedaccess.screen.invite_people",
            defaultValue: "Invite People",
            bundle: .module
        )

        public static let showInFiles = String(
            localized: "sharedaccess.screen.show_in_files",
            defaultValue: "Show in Files",
            bundle: .module
        )

        public static let inviteFooter = String(
            localized: "sharedaccess.screen.invite_footer",
            defaultValue: "Choose Collaborate and keep “Can make changes”. Send Copy makes a copy that won’t sync.",
            bundle: .module
        )

        public static let leave = String(
            localized: "sharedaccess.screen.leave",
            defaultValue: "Leave Shared Space",
            bundle: .module
        )

        public static func leaveFooter(_ space: String) -> String {
            String(
                format: String(
                    localized: "sharedaccess.screen.leave_footer",
                    defaultValue: "A copy stays on this iPhone. “%@” stays in iCloud for everyone else.",
                    bundle: .module
                ),
                space
            )
        }

        public static let leaveFooterOwner = String(
            localized: "sharedaccess.screen.leave_footer_owner",
            defaultValue: "A copy stays on this iPhone. The file stays in your iCloud Drive, and the people you invited can keep editing it. To remove their access, stop sharing it in Files.",
            bundle: .module
        )

        // MARK: - Leave confirmations

        public static func leaveConfirmTitle(_ space: String) -> String {
            String(
                format: String(localized: "sharedaccess.screen.leave_confirm.title", defaultValue: "Leave “%@”?", bundle: .module),
                space
            )
        }

        public static func leaveConfirmMessage(_ space: String) -> String {
            String(
                format: String(
                    localized: "sharedaccess.screen.leave_confirm.message",
                    defaultValue: "A copy stays on this iPhone and won’t sync. “%@” stays in iCloud for everyone else.",
                    bundle: .module
                ),
                space
            )
        }

        public static func leaveConfirmMessageOwner(_ space: String) -> String {
            String(
                format: String(
                    localized: "sharedaccess.screen.leave_confirm.message_owner",
                    defaultValue: "A copy stays on this iPhone and won’t sync. “%@” stays in your iCloud Drive, and the people you invited can keep editing it. To remove their access, stop sharing it in Files instead.",
                    bundle: .module
                ),
                space
            )
        }

        public static let leaveButton = String(localized: "sharedaccess.screen.leave_button", defaultValue: "Leave", bundle: .module)

        // MARK: - Replace confirmation

        public static func replaceConfirmTitle(_ fileName: String) -> String {
            String(
                format: String(localized: "sharedaccess.screen.replace_confirm.title", defaultValue: "Replace “%@”?", bundle: .module),
                fileName
            )
        }

        public static let replaceConfirmMessage = String(
            localized: "sharedaccess.screen.replace_confirm.message",
            defaultValue: "A file with this name is already in {appName}’s iCloud Drive folder. Replacing it overwrites the file with this space, also for everyone it’s shared with.",
            bundle: .module
        ).resolvingAppName()

        public static let replaceConfirmButton = String(
            localized: "sharedaccess.screen.replace_confirm.button",
            defaultValue: "Replace",
            bundle: .module
        )

        // MARK: - Errors

        public static let iCloudDriveOff = String(
            localized: "sharedaccess.screen.icloud_drive_off",
            defaultValue: "Turn on iCloud Drive for {appName} in the Settings app to share your space.",
            bundle: .module
        ).resolvingAppName()

        public static let failedTitle = String(
            localized: "sharedaccess.screen.failed_title",
            defaultValue: "Couldn’t Finish",
            bundle: .module
        )

        // MARK: - A picked file

        /// The texts where a shared space is a file in another app's storage (Android).
        public enum PickedFile {
            public static let notSetUpMessage = String(
                localized: "sharedaccess.screen.picked_file.not_set_up.message",
                defaultValue: "Your expenses and accounts move to a file that you can share, for example in Google Drive. Everyone you share it with edits the same data, and changes sync automatically.",
                bundle: .module
            )

            public static let joinHint = String(
                localized: "sharedaccess.screen.picked_file.join_hint",
                defaultValue: "Invited to a space? Choose the file that was shared with you.",
                bundle: .module
            )

            public static let requiresStorageApp = String(
                localized: "sharedaccess.screen.picked_file.requires_storage_app",
                defaultValue: "Requires a cloud storage app, such as Google Drive.",
                bundle: .module
            )

            public static let shareSheetMessage = String(
                localized: "sharedaccess.screen.picked_file.share_sheet.message",
                defaultValue: "Choose where to save your space, for example in Google Drive. Then share the file in that app and let people edit it.",
                bundle: .module
            )

            public static let chooseLocation = String(
                localized: "sharedaccess.screen.picked_file.choose_location",
                defaultValue: "Choose Location…",
                bundle: .module
            )

            public static let inviteFooter = String(
                localized: "sharedaccess.screen.picked_file.invite_footer",
                defaultValue: "To invite people, share this file in the app where you saved it and let them edit it.",
                bundle: .module
            )

            public static func leaveFooter(_ space: String) -> String {
                String(
                    format: String(
                        localized: "sharedaccess.screen.picked_file.leave_footer",
                        defaultValue: "A copy stays on this device. The file “%@” stays where it is for everyone else.",
                        bundle: .module
                    ),
                    space
                )
            }

            public static func leaveConfirmMessage(_ space: String) -> String {
                String(
                    format: String(
                        localized: "sharedaccess.screen.picked_file.leave_confirm.message",
                        defaultValue: "A copy stays on this device and won’t sync. The file “%@” stays where it is for everyone else.",
                        bundle: .module
                    ),
                    space
                )
            }

            /// The status line while the latest changes aren't in the space's file.
            public static let notWritten = String(
                localized: "sharedaccess.screen.picked_file.not_written",
                defaultValue: "Not saved to the file yet. Trying again.",
                bundle: .module
            )

            public static let notSaved = String(
                localized: "sharedaccess.screen.picked_file.not_saved",
                defaultValue: "Your space couldn’t be saved there. Your data on this device hasn’t changed. Try again, or choose another location.",
                bundle: .module
            )
        }
    }
}
