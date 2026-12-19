import Analytics
import Assets
import CoreUI
import SwiftUI
import UniformTypeIdentifiers

/// First screen of the CSV import flow: what the file needs, a template and the file picker.
///
/// It owns the flow's view model and pushes Review.
struct ImportTransactionsScreen: View {
    // MARK: - Constructors

    init(viewModel: ImportFlowViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(Strings.Export.importExplanation)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
                if let problem = viewModel.fileProblem {
                    problemCard(problem)
                }
                SectionHeader(Strings.Export.fileNeedsHeader)
                    .padding(.top, Spacing.sm)
                requirementsCard
                Text(Strings.Export.fileNeedsFootnote)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
                templateRow
                    .padding(.top, Spacing.xs)
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .toast($viewModel.toast)
        .accessibilityIdentifier(UITestIdentifiers.Import.startScreen)
        .safeAreaInset(edge: .bottom) { pinnedAction }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.Export.importScreenTitle)
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(
            isPresented: $viewModel.isPickingFile,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            Task { await viewModel.handlePickerResult(result) }
        }
        .sheet(
            item: Binding(
                get: { viewModel.templateFileURL.map(IdentifiableFileURL.init) },
                set: { if $0 == nil { viewModel.clearTemplateFile() } }
            )
        ) { file in
            ShareSheet(items: [file.url]) { _ in viewModel.clearTemplateFile() }
        }
        .navigationDestination(isPresented: $viewModel.showsReview) {
            ImportReviewScreen(viewModel: viewModel)
        }
        .task(id: viewModel.shouldClose) {
            // A screen under a pushed one doesn't update, so this runs once Review has popped.
            guard viewModel.shouldClose else { return }
            try? await Task.sleep(for: Constants.popDelay)
            dismiss()
        }
        .trackScreen(.importTransactions)
    }

    private var requirementsCard: some View {
        VStack(spacing: 0) {
            FormRow(
                Strings.Export.requiredColumnsLabel,
                value: Strings.Export.requiredColumnsValue,
                accessory: .none,
                showsSeparator: true
            )
            FormRow(
                Strings.Export.dateFormatLabel,
                value: Strings.Export.dateFormatValue,
                accessory: .none,
                showsSeparator: true
            )
            FormRow(
                Strings.Export.separatorLabel,
                value: Strings.Export.separatorValue,
                accessory: .none
            )
        }
        .cardBackground(.raised)
    }

    private var templateRow: some View {
        Button {
            Task { await viewModel.saveTemplate() }
        } label: {
            FormRow(Strings.Export.getTemplate, systemImage: Icons.Export.template)
                .cardBackground(.raised)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSavingTemplate)
        .accessibilityIdentifier(UITestIdentifiers.Import.templateRow)
    }

    private var pinnedAction: some View {
        PrimaryActionButton(
            viewModel.fileProblem == nil ? Strings.Export.chooseFile : Strings.Export.chooseAnotherFile,
            isLoading: viewModel.isLoadingPreview
        ) {
            viewModel.chooseFile()
        }
        .accessibilityIdentifier(UITestIdentifiers.Import.chooseFileButton)
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.xs)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: ImportFlowViewModel

    @Environment(\.dismiss)
    private var dismiss

    // MARK: - Constants

    private enum Constants {
        static let popDelay: Duration = .milliseconds(150)
    }
}

// MARK: - Private Methods
private extension ImportTransactionsScreen {
    func problemCard(_ problem: ImportFileProblem) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            ImportIconBadge(systemImage: Icons.Export.warning, style: .warning)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(problem.title)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.Text.primary)
                Text(problem.detail)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.sm)
        .cardBackground(.raised)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.Import.problemCard)
    }
}

/// The 30pt circle with a symbol used in the import flow's rows.
struct ImportIconBadge: View {
    enum Style {
        case accent
        case warning
    }

    // MARK: - Public Variables

    let systemImage: String
    let style: Style

    // MARK: - UI Structure

    var body: some View {
        Image(systemName: systemImage)
            .font(.subheadline)
            .foregroundStyle(style == .accent ? AppColors.accent : AppColors.Money.negative)
            .frame(width: Constants.size, height: Constants.size)
            .background(style == .accent ? AppColors.accentSoft : AppColors.Background.iconContainer, in: Circle())
            .accessibilityHidden(true)
    }

    // MARK: - Constants

    private enum Constants {
        static let size: CGFloat = 30
    }
}
