#if ALLOW_IAP_BYPASS
import SwiftUI

/// Developer-only screen (Settings → Developer → Space File Recovery). Plain system UI on purpose:
/// it is a debugging tool, not part of the designed app.
struct DevDocumentRecoveryScreen: View {
    // MARK: - Constructors

    init(tools: DocumentRecoveryDevTools) {
        _tools = Bindable(wrappedValue: tools)
    }

    // MARK: - UI Structure

    var body: some View {
        Form {
            testFileSection
            simulateSection
            previewSection
            if let message = tools.message {
                Section { Text(verbatim: message) }
            }
        }
        .navigationTitle(Constants.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: tools.refresh)
        .confirmationDialog(
            Constants.realLinkWarning,
            isPresented: $isConfirmingRealLink,
            titleVisibility: .visible
        ) {
            Button(Constants.simulateAnyway, role: .destructive) { tools.simulateFileProblem() }
        }
    }

    private var testFileSection: some View {
        Section {
            LabeledContent(Constants.status, value: statusText)
            Button(Constants.useTestFile) { run { await tools.useTestSharedFile() } }
                .disabled(tools.isUsingTestFile || !tools.isDocumentOpen)
            Button(Constants.deleteTestFile, role: .destructive) { run { await tools.deleteTestFile() } }
                .disabled(!tools.isUsingTestFile)
            Button(Constants.corruptTestFile, role: .destructive) { run { await tools.corruptTestFile() } }
                .disabled(!tools.isUsingTestFile)
            Button(Constants.stopUsingTestFile) { run { await tools.stopUsingTestFile() } }
                .disabled(!tools.isUsingTestFile || !tools.isDocumentOpen)
        } header: {
            Text(verbatim: Constants.testFileHeader)
        } footer: {
            Text(verbatim: Constants.testFileFooter)
        }
    }

    private var simulateSection: some View {
        Section {
            Button(Constants.simulateNow) {
                if tools.hasRealSharedFileLink {
                    isConfirmingRealLink = true
                } else {
                    tools.simulateFileProblem()
                }
            }
            .disabled(!canSimulate)
            Button(Constants.simulateSoon) { tools.simulateFileProblem(after: Constants.simulationDelay) }
                .disabled(!tools.isUsingTestFile)
            Toggle(Constants.keepFailing, isOn: $tools.keepsFailingTryAgain)
            Toggle(Constants.slowNextOpen, isOn: $tools.slowsNextOpen)
                .disabled(!tools.hasSharedFileLink)
        } header: {
            Text(verbatim: Constants.simulateHeader)
        } footer: {
            Text(verbatim: Constants.simulateFooter)
        }
    }

    private var previewSection: some View {
        Section {
            Button(Constants.previewSaved) { run { await tools.previewNewFileSaved() } }
        }
    }

    // MARK: - Private Variables

    @Bindable private var tools: DocumentRecoveryDevTools
    @State private var isConfirmingRealLink = false

    private var canSimulate: Bool {
        tools.hasSharedFileLink && tools.isDocumentOpen
    }

    private var statusText: String {
        if tools.isUsingTestFile { return Constants.statusTestFile }
        return tools.hasSharedFileLink ? Constants.statusRealLink : Constants.statusLocal
    }

    // MARK: - Constants

    private enum Constants {
        static let simulationDelay: Duration = .seconds(5)
        static let title = "Space File Recovery"
        static let status = "Linked to"
        static let statusTestFile = "Test file"
        static let statusRealLink = "A real shared file"
        static let statusLocal = "Nothing (local)"
        static let testFileHeader = "Test file"
        static let testFileFooter = "The recovery screen needs a shared link: a local file repairs itself. "
            + "The test file lives inside the app. After deleting or corrupting it, "
            + "send the app to the background and reopen it."
        static let useTestFile = "Use Test Shared File"
        static let deleteTestFile = "Delete Test File"
        static let corruptTestFile = "Corrupt Test File"
        static let stopUsingTestFile = "Stop Using Test File"
        static let simulateHeader = "Simulate"
        static let simulateFooter = "Actions on the recovery screen are real: Use Local Storage and Save to New iCloud File "
            + "change the link. Slow Next Open applies to the next launch and takes the full time limit. "
            + "Stop Simulation is at the top of the recovery screen."
        static let simulateNow = "Simulate File Problem Now"
        static let simulateSoon = "Simulate File Problem in 5 Seconds"
        static let keepFailing = "Keep Failing Try Again"
        static let slowNextOpen = "Slow Next Open"
        static let previewSaved = "Preview New File Saved"
        static let realLinkWarning = "A real shared space is linked. Actions on the recovery screen will really change it."
        static let simulateAnyway = "Simulate Anyway"
    }
}

// MARK: - Private Methods

private extension DevDocumentRecoveryScreen {
    func run(_ action: @escaping () async -> Void) {
        Task { await action() }
    }
}
#endif
