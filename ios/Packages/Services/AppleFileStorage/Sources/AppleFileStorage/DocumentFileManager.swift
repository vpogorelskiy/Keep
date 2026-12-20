import CoreUtilities
import Foundation
import StorageApi

// MARK: - Protocol

protocol DocumentFileManaging {
    func defaultLocalFileURL() -> URL
    /// Writes `initialData` when nothing is at `url`.
    ///
    /// Only for the sandbox file: an evicted iCloud file looks missing here, and writing it would
    /// compete with the real one.
    func ensureFileExists(at url: URL, initialData: Data)
    /// Writes `data` to `url`, first copying a file already there to `<name>.backup.<extension>`.
    func replaceKeepingBackup(at url: URL, with data: Data) throws
    func writeTemporaryDocumentCopy(data: Data) throws -> URL
    func writeNewDocument(name: String, data: Data) throws -> URL
}

// MARK: - Implementation

final class DocumentFileManager {

    // MARK: - Constructors

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    // MARK: - Private Variables

    private let fileManager: FileManager

    private enum Constants {
        static let backupSuffix = "backup"
    }
}

// MARK: - DocumentFileManaging

extension DocumentFileManager: DocumentFileManaging {
    func defaultLocalFileURL() -> URL {
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsPath.appendingPathComponent(AutomergeDocumentFileNaming.defaultDocumentFileName)
    }

    func ensureFileExists(at url: URL, initialData: Data) {
        guard !fileManager.fileExists(atPath: url.path) else { return }
        try? initialData.write(to: url, options: .atomic)
        Logger.shared.debug("Created new empty Automerge document at \(url.path)")
    }

    func replaceKeepingBackup(at url: URL, with data: Data) throws {
        if fileManager.fileExists(atPath: url.path) {
            let backupURL = url.deletingPathExtension()
                .appendingPathExtension(Constants.backupSuffix)
                .appendingPathExtension(url.pathExtension)
            try? fileManager.removeItem(at: backupURL)
            try fileManager.copyItem(at: url, to: backupURL)
            Logger.shared.info("Kept a backup of \(url.lastPathComponent) at \(backupURL.lastPathComponent)")
        }
        try data.write(to: url, options: .atomic)
    }

    func writeTemporaryDocumentCopy(data: Data) throws -> URL {
        let tempURL = fileManager.temporaryDirectory
            .appendingPathComponent(AutomergeDocumentFileNaming.defaultDocumentFileName)
        try data.write(to: tempURL, options: .atomic)
        return tempURL
    }

    func writeNewDocument(name: String, data: Data) throws -> URL {
        let tempURL = fileManager.temporaryDirectory
            .appendingPathComponent(AutomergeDocumentFileNaming.customDocumentFileName(name: name))
        try data.write(to: tempURL, options: .atomic)
        return tempURL
    }
}
