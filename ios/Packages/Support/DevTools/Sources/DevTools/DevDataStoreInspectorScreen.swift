#if ALLOW_IAP_BYPASS
import StorageApi
import SwiftUI
import UIKit

/// Developer-only screen (Settings → Developer → Data Store Inspector). Plain system UI on purpose:
/// it is a debugging tool, not part of the designed app.
struct DevDataStoreInspectorScreen: View {
    // MARK: - Constructors

    init(inspector: DevDataStoreInspector) {
        self.inspector = inspector
    }

    // MARK: - UI Structure

    var body: some View {
        Form {
            documentSection
            localStoreSection
        }
        .navigationTitle(Constants.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(Constants.refresh) { inspector.refresh() }
                .disabled(inspector.isComputing)
        }
        .textSelection(.enabled)
        .task { await inspector.refreshNow() }
    }

    private var documentSection: some View {
        Section(Constants.documentHeader) {
            switch inspector.documentSection {
            case .loading:
                Text(verbatim: Constants.computing)
            case .unavailable:
                Text(verbatim: Constants.noDocument)
            case .failed(let message):
                Text(verbatim: message)
            case .ready(let facts):
                documentRows(facts)
            }
        }
    }

    private var localStoreSection: some View {
        Section(Constants.localStoreHeader) {
            switch inspector.localStoreSection {
            case .loading:
                Text(verbatim: Constants.computing)
            case .failed(let message):
                Text(verbatim: message)
            case .ready(let diagnostics):
                localStoreRows(diagnostics)
            }
        }
    }

    // MARK: - Private Variables

    @ObservedObject private var inspector: DevDataStoreInspector

    // MARK: - Constants

    private enum Constants {
        static let title = "Data Store Inspector"
        static let refresh = "Refresh"
        static let documentHeader = "Sync Document"
        static let localStoreHeader = "Local Store"
        static let file = "File"
        static let size = "Size"
        static let walSize = "WAL Size"
        static let formatVersion = "Format Version"
        static let documentChecksum = "Document Checksum"
        static let storeChecksum = "Store Checksum"
        static let copyChecksum = "Copy Checksum"
        static let computing = "Computing…"
        static let noDocument = "No document open."
        static let inMemory = "In-memory (test)"
        /// Checksums show shortened, the copy menu carries the full value.
        static let shortChecksumLength = 12
        static let kilobyte: Double = 1024
        static let megabyte: Double = 1024 * 1024
    }
}

// MARK: - Private Methods

private extension DevDataStoreInspectorScreen {
    @ViewBuilder
    func documentRows(_ facts: DevDataStoreInspector.DocumentFacts) -> some View {
        LabeledContent(Constants.file, value: facts.fileURL.path)
        LabeledContent(Constants.size, value: byteText(facts.fileSizeBytes))
        LabeledContent(Constants.formatVersion, value: "\(facts.formatVersion)")
        ForEach(facts.collections) { collection in
            collectionRow(collection)
        }
        checksumRow(Constants.documentChecksum, facts.checksumHex)
    }

    func collectionRow(_ facts: DevDataStoreInspector.CollectionFacts) -> some View {
        LabeledContent {
            Text(verbatim: "\(facts.liveCount) live, \(facts.tombstoneCount) deleted, \(short(facts.checksumHex))")
                .multilineTextAlignment(.trailing)
        } label: {
            Text(verbatim: facts.collection.rawValue)
        }
        .contextMenu {
            Button(Constants.copyChecksum) { copy(facts.checksumHex) }
        }
    }

    @ViewBuilder
    func localStoreRows(_ diagnostics: LocalStoreDiagnostics) -> some View {
        LabeledContent(Constants.file, value: diagnostics.fileURL?.path ?? Constants.inMemory)
        LabeledContent(Constants.size, value: byteText(diagnostics.fileSizeBytes))
        if let walBytes = diagnostics.walFileSizeBytes {
            LabeledContent(Constants.walSize, value: byteText(walBytes))
        }
        ForEach(diagnostics.syncedTables, id: \.name) { table in
            tableRow(table)
        }
        ForEach(diagnostics.localOnlyTables, id: \.name) { table in
            tableRow(table)
        }
        checksumRow(Constants.storeChecksum, diagnostics.contentChecksumHex)
    }

    func tableRow(_ table: LocalTableDiagnostics) -> some View {
        LabeledContent {
            Text(verbatim: "\(table.rowCount) rows, \(short(table.contentChecksumHex))")
                .multilineTextAlignment(.trailing)
        } label: {
            Text(verbatim: table.name)
        }
        .contextMenu {
            Button(Constants.copyChecksum) { copy(table.contentChecksumHex) }
        }
    }

    func checksumRow(_ title: String, _ checksumHex: String) -> some View {
        LabeledContent(title, value: short(checksumHex))
            .contextMenu {
                Button(Constants.copyChecksum) { copy(checksumHex) }
            }
    }

    func short(_ checksumHex: String) -> String {
        String(checksumHex.prefix(Constants.shortChecksumLength))
    }

    func byteText(_ bytes: Int?) -> String {
        guard let bytes else { return "—" }
        if bytes >= Int(Constants.megabyte) {
            return String(format: "%.1f MB", Double(bytes) / Constants.megabyte)
        }
        if bytes >= Int(Constants.kilobyte) {
            return String(format: "%.1f KB", Double(bytes) / Constants.kilobyte)
        }
        return "\(bytes) B"
    }

    func copy(_ text: String) {
        UIPasteboard.general.string = text
    }
}
#endif
