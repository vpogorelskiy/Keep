import Assets
import ExportApi
import Foundation

// Language-neutral text and the technical format values stay in code; everything else is localized.
extension Strings {
    public enum Export {
        public static let noValue = "—"
        public static let listSeparator = " · "
        public static let requiredColumnsValue = "date, type"
        public static let dateFormatValue = "YYYY-MM-DD"

        // MARK: - Text

        public static let screenTitle = String(
            localized: "export.title",
            defaultValue: "Export transactions",
            bundle: .module
        )

        public static let periodHeader = String(
            localized: "export.period_header",
            defaultValue: "Period",
            bundle: .module
        )

        public static let periodAllTime = String(
            localized: "export.period_all_time",
            defaultValue: "All time",
            bundle: .module
        )

        public static let periodThisYear = String(
            localized: "export.period_this_year",
            defaultValue: "This year",
            bundle: .module
        )

        public static let periodCustom = String(
            localized: "export.period_custom",
            defaultValue: "Custom",
            bundle: .module
        )

        public static let fromLabel = String(
            localized: "export.from",
            defaultValue: "From",
            bundle: .module
        )

        public static let toLabel = String(
            localized: "export.to",
            defaultValue: "To",
            bundle: .module
        )

        public static let summaryHeader = String(
            localized: "export.summary_header",
            defaultValue: "Summary",
            bundle: .module
        )

        public static let transactionsLabel = String(
            localized: "export.transactions_label",
            defaultValue: "Transactions",
            bundle: .module
        )

        public static let datesLabel = String(
            localized: "export.dates_label",
            defaultValue: "Dates",
            bundle: .module
        )

        public static let fileLabel = String(
            localized: "export.file_label",
            defaultValue: "File",
            bundle: .module
        )

        public static let footnote = String(
            localized: "export.footnote",
            defaultValue: "Includes dates, amounts, accounts, categories, tags and notes. You can import it back into {appName} or open it in Numbers or Excel.",
            bundle: .module
        ).resolvingAppName()

        public static let emptyMessage = String(
            localized: "export.empty_message",
            defaultValue: "No transactions in this period",
            bundle: .module
        )

        public static let summaryFailed = String(
            localized: "export.summary_failed",
            defaultValue: "Couldn't load this period.",
            bundle: .module
        )

        public static let rollbackIncomplete = String(
            localized: "import.rollback_incomplete",
            defaultValue: "Some imported items couldn't be removed. Check your transactions, accounts and categories.",
            bundle: .module
        )

        public static let exportFailedTitle = String(
            localized: "export.failed_title",
            defaultValue: "Export failed",
            bundle: .module
        )

        public static let fileFailed = String(
            localized: "export.file_failed",
            defaultValue: "The file couldn't be created. Please try again.",
            bundle: .module
        )

        public static let importScreenTitle = String(
            localized: "import.title",
            defaultValue: "Import transactions",
            bundle: .module
        )

        public static let importExplanation = String(
            localized: "import.explanation",
            defaultValue: "Add transactions from a CSV file. You'll be able to review everything before it's saved.",
            bundle: .module
        )

        public static let fileNeedsHeader = String(
            localized: "import.file_needs_header",
            defaultValue: "What the file needs",
            bundle: .module
        )

        public static let requiredColumnsLabel = String(
            localized: "import.required_columns",
            defaultValue: "Required columns",
            bundle: .module
        )

        public static let dateFormatLabel = String(
            localized: "import.date_format",
            defaultValue: "Date format",
            bundle: .module
        )

        public static let separatorLabel = String(
            localized: "import.separator",
            defaultValue: "Separator",
            bundle: .module
        )

        public static let separatorValue = String(
            localized: "import.separator_value",
            defaultValue: "Comma or semicolon",
            bundle: .module
        )

        public static let fileNeedsFootnote = String(
            localized: "import.file_needs_footnote",
            defaultValue: "Expense rows also need from_amount and from_account, income rows need to_amount and to_account. The template shows every column.",
            bundle: .module
        )

        public static let getTemplate = String(
            localized: "import.get_template",
            defaultValue: "Get a template",
            bundle: .module
        )

        public static let chooseFile = String(
            localized: "import.choose_file",
            defaultValue: "Choose CSV file",
            bundle: .module
        )

        public static let chooseAnotherFile = String(
            localized: "import.choose_another_file",
            defaultValue: "Choose another file",
            bundle: .module
        )

        public static let fileProblemTitle = String(
            localized: "import.file_problem_title",
            defaultValue: "This file can't be read",
            bundle: .module
        )

        public static let fileProblemEmpty = String(
            localized: "import.file_problem_empty",
            defaultValue: "There are no transactions in this file. Add some rows or start from the template.",
            bundle: .module
        )

        public static let fileProblemUnreadable = String(
            localized: "import.file_problem_unreadable",
            defaultValue: "Save it as a CSV file in UTF-8 and try again.",
            bundle: .module
        )

        public static let reviewTitle = String(
            localized: "import.review_title",
            defaultValue: "Review import",
            bundle: .module
        )

        public static let newItemsHeader = String(
            localized: "import.new_items_header",
            defaultValue: "New items",
            bundle: .module
        )

        public static let duplicatesHeader = String(
            localized: "import.duplicates_header",
            defaultValue: "Duplicates",
            bundle: .module
        )

        public static let skip = String(
            localized: "import.skip",
            defaultValue: "Skip",
            bundle: .module
        )

        public static let importAnyway = String(
            localized: "import.import_anyway",
            defaultValue: "Import anyway",
            bundle: .module
        )

        public static let importAction = String(
            localized: "import.import_action",
            defaultValue: "Import",
            bundle: .module
        )

        public static let duplicatesTitle = String(
            localized: "import.duplicates_title",
            defaultValue: "Review duplicates",
            bundle: .module
        )

        public static let duplicatesExplanation = String(
            localized: "import.duplicates_explanation",
            defaultValue: "These rows match on day, amount and account. Details that differ are highlighted.",
            bundle: .module
        )

        public static let alreadyInApp = String(
            localized: "import.already_in_app",
            defaultValue: "Already in {appName}",
            bundle: .module
        ).resolvingAppName()

        public static let issuesTitle = String(
            localized: "import.issues_title",
            defaultValue: "Import issues",
            bundle: .module
        )

        public static let saveRowsToFix = String(
            localized: "import.save_rows_to_fix",
            defaultValue: "Save rows to fix",
            bundle: .module
        )

        public static let importingTitle = String(
            localized: "import.importing_title",
            defaultValue: "Importing",
            bundle: .module
        )

        public static let progressNote = String(
            localized: "import.progress_note",
            defaultValue: "Keep the app open. If you cancel, nothing is added.",
            bundle: .module
        )

        public static let cancelling = String(
            localized: "import.cancelling",
            defaultValue: "Canceling…",
            bundle: .module
        )

        public static let importFailedMessage = String(
            localized: "import.failed_message",
            defaultValue: "The import failed. Nothing was added.",
            bundle: .module
        )

        public static let resultTitle = String(
            localized: "import.result_title",
            defaultValue: "Import complete",
            bundle: .module
        )

        public static let added = String(
            localized: "import.added",
            defaultValue: "Added",
            bundle: .module
        )

        public static let skippedDuplicates = String(
            localized: "import.skipped_duplicates",
            defaultValue: "Skipped as duplicates",
            bundle: .module
        )

        public static let skippedMissingItems = String(
            localized: "import.skipped_missing_items",
            defaultValue: "Skipped, new items off",
            bundle: .module
        )

        public static let couldNotImport = String(
            localized: "import.could_not_import",
            defaultValue: "Couldn't be imported",
            bundle: .module
        )

        // MARK: - Counts

        public static func exportButton(count: Int) -> String {
            let format = String(
                localized: "export.button",
                defaultValue: "Export %lld transactions",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func exportedToast(count: Int) -> String {
            let format = String(
                localized: "export.toast",
                defaultValue: "Exported %lld transactions",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func rowCount(_ count: Int) -> String {
            let format = String(
                localized: "import.row_count",
                defaultValue: "%lld rows",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func newAccounts(count: Int) -> String {
            let format = String(
                localized: "import.new_accounts",
                defaultValue: "%lld new accounts",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func newCategories(count: Int) -> String {
            let format = String(
                localized: "import.new_categories",
                defaultValue: "%lld new categories",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func rowsWillBeSkipped(count: Int) -> String {
            let format = String(
                localized: "import.rows_skipped",
                defaultValue: "%lld rows that use them will be skipped",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func duplicatesFound(count: Int) -> String {
            let format = String(
                localized: "import.duplicates_found",
                defaultValue: "%lld look like transactions you already have",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func reviewDuplicates(count: Int) -> String {
            let format = String(
                localized: "import.review_duplicates",
                defaultValue: "Review %lld duplicates",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func rowsCantImport(count: Int) -> String {
            let format = String(
                localized: "import.rows_cant_import",
                defaultValue: "%lld rows can't be imported",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func importButton(count: Int) -> String {
            let format = String(
                localized: "import.button",
                defaultValue: "Import %lld transactions",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func transactionsAdded(count: Int) -> String {
            let format = String(
                localized: "import.transactions_added",
                defaultValue: "%lld transactions added",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func issuesFootnote(count: Int) -> String {
            let format = String(
                localized: "import.issues_footnote",
                defaultValue: "Save these rows as a new file, fix them and import it. The file has only these %lld rows, so nothing gets added twice.",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func rowNumber(_ count: Int) -> String {
            let format = String(
                localized: "import.row_number",
                defaultValue: "Row %lld",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        public static func inYourFile(row: Int) -> String {
            let format = String(
                localized: "import.in_your_file",
                defaultValue: "In your file · row %lld",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, row)
        }

        // MARK: - Composed

        public static func dateRange(from: String, to: String) -> String {
            "\(from) – \(to)"
        }

        public static func fileDetails(rows: String, dates: String) -> String {
            "\(rows)\(listSeparator)\(dates)"
        }

        public static func mixedDuplicates(imported: Int, skipped: Int) -> String {
            let format = String(
                localized: "import.mixed_duplicates",
                defaultValue: "%1$lld will be imported, %2$lld skipped",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, imported, skipped)
        }

        public static func progressCount(current: Int, total: Int) -> String {
            let format = String(
                localized: "import.progress_count",
                defaultValue: "%1$lld of %2$lld",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, current, total)
        }

        public static func fromFile(_ name: String) -> String {
            let format = String(localized: "import.from_file", defaultValue: "from %@", bundle: .module)
            return String(format: format, name)
        }

        public static func fileProblemMissingColumns(_ columns: String) -> String {
            let format = String(
                localized: "import.file_problem_missing_columns",
                defaultValue: "The “%@” column is missing. Add it to your file or start from the template.",
                bundle: .module
            )
            return String(format: format, columns)
        }

        // MARK: - Issue reasons

        public static func issueReason(_ reason: ImportRowIssueReason) -> String {
            switch reason {
            case .missingDate:
                return String(localized: "import.issue.missing_date", defaultValue: "Date is missing", bundle: .module)
            case .invalidDate:
                return String(localized: "import.issue.invalid_date", defaultValue: "Date isn't in a format {appName} can read", bundle: .module).resolvingAppName()
            case .invalidType:
                return String(localized: "import.issue.invalid_type", defaultValue: "Type must be expense, income or transfer", bundle: .module)
            case .invalidAmount:
                return String(localized: "import.issue.invalid_amount", defaultValue: "Amount isn't a number", bundle: .module)
            case .missingAccount:
                return String(localized: "import.issue.missing_account", defaultValue: "Account is missing", bundle: .module)
            case .incompleteTransferAmount:
                return String(localized: "import.issue.incomplete_transfer", defaultValue: "Transfer needs both to_amount and to_currency", bundle: .module)
            case .unreadable:
                return String(localized: "import.issue.unreadable", defaultValue: "This row can't be read", bundle: .module)
            case .otherRowInSplitFailed:
                return String(localized: "import.issue.split_row_failed", defaultValue: "Another row in this split can't be imported", bundle: .module)
            case .inconsistentSplit:
                return String(localized: "import.issue.inconsistent_split", defaultValue: "Rows in this split need the same type and account", bundle: .module)
            case .saveFailed:
                return String(localized: "import.issue.save_failed", defaultValue: "This row couldn't be saved", bundle: .module)
            }
        }

        // MARK: - Aliases

        public static var templateFailed: String { fileFailed }
        public static var issuesFileFailed: String { fileFailed }
        public static var exportFailedMessage: String { fileFailed }
    }
}
