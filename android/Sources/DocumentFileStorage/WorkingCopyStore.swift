import CoreDomain
import CoreUtilities
import Foundation

/// The last contents this device wrote, or tried to write, to each shared document.
///
/// The copies live in the app's own storage and are replaced atomically. They bring back changes the shared
/// document never got or lost to another writer (ADR 0086). Next to a document's copy there can be:
/// - `<name>.writing`: the bytes of a write that didn't finish, when they aren't the start of the copy.
/// - `<name>.unmerged-<id>`: an earlier copy that couldn't be merged. The app doesn't read it again.
struct WorkingCopyStore: Sendable {
    // MARK: - Public Variables

    let directory: URL

    // MARK: - Constructors

    init(directory: URL) {
        self.directory = directory
    }

    // MARK: - Public Methods

    /// Returns the copy kept for the document, or `nil` when there is none.
    /// - Throws: An error when there is one that can't be read.
    func contents(for url: URL) throws -> Data? {
        try contentsOfFile(at: fileURL(for: url))
    }

    func save(
        _ contents: Data,
        for url: URL
    ) throws {
        try write(contents, to: fileURL(for: url))
    }

    /// Moves the document's copy out of the way, so that the next ``save(_:for:)`` doesn't replace it.
    func setAside(for url: URL) throws {
        try lock.withLock {
            let copy = fileURL(for: url)
            guard FileManager.default.fileExists(atPath: copy.path) else { return }
            try FileManager.default.moveItem(at: copy, to: fileURL(for: url, suffix: Constants.unmergedSuffix + UUID().uuidString))
        }
    }

    /// Returns the bytes of a write that didn't finish, or `nil` when none are kept.
    /// - Throws: An error when they can't be read.
    func interruptedWrite(for url: URL) throws -> Data? {
        try contentsOfFile(at: fileURL(for: url, suffix: Constants.writingSuffix))
    }

    func saveInterruptedWrite(
        _ contents: Data,
        for url: URL
    ) throws {
        try write(contents, to: fileURL(for: url, suffix: Constants.writingSuffix))
    }

    /// Best effort: a failure is logged.
    func removeInterruptedWrite(for url: URL) {
        removeItem(at: fileURL(for: url, suffix: Constants.writingSuffix))
    }

    /// Removes the copy of a document that has everything in it, but not one that was set aside.
    ///
    /// Best effort: a failure is logged.
    func removeWritten(for url: URL) {
        removeItem(at: fileURL(for: url))
        removeInterruptedWrite(for: url)
    }

    /// Removes everything kept for the document. Best effort: a failure is logged.
    func removeAll(for url: URL) {
        let name = fileURL(for: url).lastPathComponent
        removeFiles { $0.hasPrefix(name) }
    }

    /// Removes everything kept for any document but those at `keptURLs`. Best effort: a failure is logged.
    func removeAll(except keptURLs: [URL]) {
        let keptNames = keptURLs.map { fileURL(for: $0).lastPathComponent }
        removeFiles { name in !keptNames.contains { name.hasPrefix($0) } }
    }

    // MARK: - Private Variables

    /// Shared by the copies of this value. Saving goes through a temporary file in the directory, which removing
    /// must not take away.
    private let lock = NSLock()

    // MARK: - Constants

    private enum Constants {
        static let writingSuffix = ".writing"
        static let unmergedSuffix = ".unmerged-"
    }
}

// MARK: - Private Methods

private extension WorkingCopyStore {
    /// Named after a hash: an address can be longer than a file name may be.
    func fileURL(
        for url: URL,
        suffix: String = ""
    ) -> URL {
        let hash = HexEncoding.lowercase(SHA256Hasher.hash(Array(url.absoluteString.utf8)))
        return directory.appendingPathComponent(hash + suffix, isDirectory: false)
    }

    func contentsOfFile(at file: URL) throws -> Data? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try Data(contentsOf: file)
    }

    func write(
        _ contents: Data,
        to file: URL
    ) throws {
        try lock.withLock {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try contents.write(to: file, options: .atomic)
        }
    }

    func removeFiles(where matches: (_ name: String) -> Bool) {
        lock.lock()
        defer { lock.unlock() }
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        do {
            for file in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            where matches(file.lastPathComponent) {
                removeItem(at: file)
            }
        } catch {
            Logger.shared.error("[WorkingCopyStore] can't list the kept copies: \(error)")
        }
    }

    func removeItem(at url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            Logger.shared.error("[WorkingCopyStore] can't remove \(url.lastPathComponent): \(error)")
        }
    }
}
