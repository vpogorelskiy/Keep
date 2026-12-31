import Analytics
import Assets
import CoreUI
import ExportApi
import SwiftUI

/// The rows that can't be imported and why, with a way to save just those rows to fix them.
struct ImportIssuesScreen: View {
    // MARK: - Public Variables

    @Bindable var viewModel: ImportFlowViewModel

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionHeader(Strings.Export.rowsCantImport(count: viewModel.issues.count))
                issuesCard
                Text(Strings.Export.issuesFootnote(count: viewModel.issues.count))
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .toast($viewModel.toast)
        .accessibilityIdentifier(UITestIdentifiers.Import.issuesScreen)
        .safeAreaInset(edge: .bottom) {
            PrimaryActionButton(Strings.Export.saveRowsToFix, isLoading: viewModel.isSavingIssues) {
                Task { await viewModel.saveIssuesFile() }
            }
            .accessibilityIdentifier(UITestIdentifiers.Import.saveIssuesButton)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.xs)
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.Export.issuesTitle)
        .navigationBarTitleDisplayMode(.inline)
        .saveFileSheet(item: issuesFile, onFailed: viewModel.issuesFileSavingFailed)
        .trackScreen(.importIssues)
    }

    private var issuesCard: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(viewModel.issues.enumerated()), id: \.element.id) { index, issue in
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(Strings.Export.rowNumber(issue.lineNumber))
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                    Text(Strings.Export.issueReason(issue.reason))
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: Size.row, alignment: .leading)
                .padding(.horizontal, Spacing.md)
                .accessibilityElement(children: .combine)
                .overlay(alignment: .bottom) {
                    if index < viewModel.issues.count - 1 {
                        AppColors.separator
                            .frame(height: Constants.separatorHeight)
                            .padding(.leading, Spacing.md)
                    }
                }
            }
        }
        .cardBackground(.raised)
    }

    /// The issues file being shared; cleared, and its file deleted, when the share sheet closes.
    private var issuesFile: Binding<URL?> {
        Binding(
            get: { viewModel.issuesFileURL },
            set: { if $0 == nil { viewModel.clearIssuesFile() } }
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let separatorHeight: CGFloat = 1
    }
}
