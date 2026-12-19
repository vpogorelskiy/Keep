import Assets
import Foundation

extension Strings {
    public enum Tags {
        public static let title = String(
            localized: "tags.title",
            defaultValue: "Tags",
            bundle: .module
        )
        public static let searchPlaceholder = String(
            localized: "tags.search.placeholder",
            defaultValue: "Search or add a tag",
            bundle: .module
        )
        public static let unused = String(
            localized: "tags.unused",
            defaultValue: "Unused",
            bundle: .module
        )
        public static let emptyTitle = String(
            localized: "tags.empty.title",
            defaultValue: "No tags yet",
            bundle: .module
        )
        public static let emptyMessage = String(
            localized: "tags.empty.message",
            defaultValue: "Tags group transactions across categories, like “vacation” or “kids”.",
            bundle: .module
        )
        public static let addTag = String(
            localized: "tags.add_tag",
            defaultValue: "Add Tag",
            bundle: .module
        )
        public static let newTagTitle = String(
            localized: "tags.new.title",
            defaultValue: "New Tag",
            bundle: .module
        )
        public static let namePlaceholder = String(
            localized: "tags.name.placeholder",
            defaultValue: "Tag name",
            bundle: .module
        )
        public static let renameTitle = String(
            localized: "tags.rename.title",
            defaultValue: "Rename Tag",
            bundle: .module
        )
        public static let renameAction = String(
            localized: "tags.rename.action",
            defaultValue: "Rename",
            bundle: .module
        )
        public static let deleteConfirmAction = String(
            localized: "tags.delete.confirm.action",
            defaultValue: "Delete Tag",
            bundle: .module
        )
        public static let undo = String(
            localized: "tags.undo",
            defaultValue: "Undo",
            bundle: .module
        )
        public static let addError = String(
            localized: "tags.add.error",
            defaultValue: "Couldn’t add the tag. Try again.",
            bundle: .module
        )
        public static let sectionSelected = String(
            localized: "tags.section.selected",
            defaultValue: "Selected",
            bundle: .module
        )
        public static let sectionRecent = String(
            localized: "tags.section.recent",
            defaultValue: "Recent",
            bundle: .module
        )
        public static let sectionAll = String(
            localized: "tags.section.all",
            defaultValue: "All Tags",
            bundle: .module
        )

        /// "Add “road trip”": `name` as it will be saved.
        public static func addRow(_ name: String) -> String {
            format(String(localized: "tags.add.row", defaultValue: "Add “%@”", bundle: .module), name)
        }

        public static func noMatch(_ name: String) -> String {
            format(String(localized: "tags.search.no_match", defaultValue: "No tags match “%@”.", bundle: .module), name)
        }

        public static func nameExists(_ name: String) -> String {
            format(
                String(
                    localized: "tags.name.exists",
                    defaultValue: "“%@” already exists. Enter a different name.",
                    bundle: .module
                ),
                name
            )
        }

        public static func usedBy(_ count: Int) -> String {
            format(String(localized: "tags.rename.used_by", defaultValue: "Used by %lld transactions.", bundle: .module), count)
        }

        public static func deleteConfirmTitle(_ name: String) -> String {
            format(String(localized: "tags.delete.confirm.title", defaultValue: "Delete “%@”?", bundle: .module), name)
        }

        public static func deleteConfirmMessage(_ count: Int) -> String {
            format(
                String(
                    localized: "tags.delete.confirm.message",
                    defaultValue: "It will be removed from %lld transactions. The transactions stay.",
                    bundle: .module
                ),
                count
            )
        }

        public static func deleted(_ name: String) -> String {
            format(String(localized: "tags.deleted", defaultValue: "“%@” deleted", bundle: .module), name)
        }

        public static func restoreError(_ name: String) -> String {
            format(String(localized: "tags.restore.error", defaultValue: "Couldn’t restore “%@”.", bundle: .module), name)
        }

        public static func renameError(_ name: String) -> String {
            format(String(localized: "tags.rename.error", defaultValue: "Couldn’t rename “%@”. Try again.", bundle: .module), name)
        }

        public static func deleteError(_ name: String) -> String {
            format(String(localized: "tags.delete.error", defaultValue: "Couldn’t delete “%@”. Try again.", bundle: .module), name)
        }
    }
}

// MARK: - Private Methods

private extension Strings.Tags {
    static func format(
        _ format: String,
        _ arguments: CVarArg...
    ) -> String {
        // The variadic form of `localizedStringWithFormat` can't forward an argument list.
        String(format: format, locale: Locale.current, arguments: arguments)
    }
}
