import Analytics
import Assets
import CoreUI
import SwiftUI

/// CSV export: choose a period, see what the file will contain, share it.
struct ExportTransactionsScreen: View {
    // MARK: - Constructors

    init(viewModel: ExportTransactionsViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionHeader(Strings.Export.periodHeader)
                periodControl
                if viewModel.period == .custom {
                    customRangeCard
                        .padding(.top, Spacing.xs)
                }
                SectionHeader(Strings.Export.summaryHeader)
                    .padding(.top, Spacing.md)
                summaryCard
                Text(Strings.Export.footnote)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .toast($viewModel.toast)
        .accessibilityIdentifier(UITestIdentifiers.Export.screen)
        .safeAreaInset(edge: .bottom) { pinnedAction }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.Export.screenTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { viewModel.start() }
        .sheet(
            item: Binding(
                get: { viewModel.exportedFileURL.map(IdentifiableFileURL.init) },
                set: { if $0 == nil { viewModel.clearExportedFile() } }
            )
        ) { file in
            ShareSheet(items: [file.url]) { viewModel.finishSharing(completed: $0) }
        }
        .alert(
            Strings.Export.exportFailedTitle,
            isPresented: Binding(
                get: { viewModel.exportError != nil },
                set: { if !$0 { viewModel.exportError = nil } }
            )
        ) {
            Button(Strings.Common.done) {}
        } message: {
            Text(viewModel.exportError ?? "")
        }
        .trackScreen(.exportTransactions)
    }

    private var periodControl: some View {
        CapsuleSegmentedControl(
            selection: $viewModel.period,
            segments: [
                .init(.allTime, title: Strings.Export.periodAllTime),
                .init(.thisYear, title: Strings.Export.periodThisYear),
                .init(.custom, title: Strings.Export.periodCustom)
            ]
        )
        .accessibilityIdentifier(UITestIdentifiers.Export.period)
    }

    private var customRangeCard: some View {
        VStack(spacing: 0) {
            dateRow(
                Strings.Export.fromLabel,
                selection: $viewModel.customFrom,
                range: Date.distantPast...viewModel.customTo,
                identifier: UITestIdentifiers.Export.fromDate
            )
            AppColors.separator
                .frame(height: Constants.separatorHeight)
                .padding(.leading, Spacing.md)
            dateRow(
                Strings.Export.toLabel,
                selection: $viewModel.customTo,
                range: viewModel.customFrom...viewModel.today,
                identifier: UITestIdentifiers.Export.toDate
            )
        }
        .cardBackground(.raised)
    }

    private var summaryCard: some View {
        VStack(spacing: 0) {
            FormRow(
                Strings.Export.transactionsLabel,
                value: viewModel.summary?.transactionCount.formatted() ?? Strings.Export.noValue,
                accessory: .none,
                showsSeparator: true
            )
            .accessibilityIdentifier(UITestIdentifiers.Export.count)
            FormRow(
                Strings.Export.datesLabel,
                value: viewModel.datesText,
                accessory: .none,
                showsSeparator: !viewModel.isEmpty
            )
            .accessibilityIdentifier(UITestIdentifiers.Export.dates)
            if !viewModel.isEmpty {
                FormRow(
                    Strings.Export.fileLabel,
                    value: viewModel.summary?.fileName,
                    accessory: .none
                )
            }
        }
        .cardBackground(.raised)
    }

    private var pinnedAction: some View {
        VStack(spacing: Spacing.sm) {
            if viewModel.summaryFailed {
                HStack(spacing: Spacing.xs) {
                    Text(Strings.Export.summaryFailed)
                        .foregroundStyle(AppColors.Text.secondary)
                    Button(Strings.Common.tryAgain) { viewModel.start() }
                        .tint(AppColors.accent)
                }
                .font(AppFonts.footnote)
            }
            if viewModel.isEmpty {
                Text(Strings.Export.emptyMessage)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .accessibilityIdentifier(UITestIdentifiers.Export.emptyMessage)
            }
            PrimaryActionButton(
                viewModel.buttonTitle,
                isEnabled: viewModel.canExport,
                isLoading: viewModel.isExporting
            ) {
                Task { await viewModel.export() }
            }
            .accessibilityIdentifier(UITestIdentifiers.Export.exportButton)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.xs)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: ExportTransactionsViewModel

    // MARK: - Constants

    private enum Constants {
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods
private extension ExportTransactionsScreen {
    func dateRow(
        _ title: String,
        selection: Binding<Date>,
        range: ClosedRange<Date>,
        identifier: String
    ) -> some View {
        DatePicker(title, selection: selection, in: range, displayedComponents: .date)
            .font(AppFonts.body)
            .foregroundStyle(AppColors.Text.primary)
            .tint(AppColors.accent)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.touchTarget)
            .accessibilityIdentifier(identifier)
    }
}

/// Makes a file URL presentable with `.sheet(item:)`.
struct IdentifiableFileURL: Identifiable {
    // MARK: - Public Variables

    let url: URL
    var id: String { url.absoluteString }
}
