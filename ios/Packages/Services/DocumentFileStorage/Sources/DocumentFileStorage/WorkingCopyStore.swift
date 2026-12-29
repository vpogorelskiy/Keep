import CoreDomain
import CoreUtilities
import Foundation

/// The last contents this device wrote, or tried to write, to each shared document.
///
/// The copies live in the app's own storage and are replaced atomically. They bring back changes the shared
/// document never got or lost to another writer (ADR 0085).
struct WorkingCopyStore: Sendable {
    // MARK: - Public Variables

    let directory: URL

    // MARK: - Constructors

    init(directory: URL) {
        self.directory = directory
    }

    // MARK: - Public Methods

    /// Returns the copy kept for the document, or `nil` when there is none or it can't be read.
    func contents(for url: URL) -> Data? {
        let copy = fileURL(for: url)
        guard FileManager.default.fileExists(atPath: copy.path) else { return nil }
        do {
            return try Data(contentsOf: copy)
        } catch {
            Logger.shared.error("[WorkingCopyStore] can't read the kept copy: \(error)")
            return nil
        }
    }

    func save(
        _ contents: Data,
        for url: URL
    ) throws {
        try lock.withLock {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try contents.write(to: fileURL(for: url), options: .atomic)
        }
    }

    /// Removes the document's copy. Best effort: a failure is logged.
    func remove(for url: URL) {
        removeItem(at: fileURL(for: url))
    }

    /// Removes every copy but the one of the document at `keptURL`. Best effort: a failure is logged.
    func removeAll(except keptURL: URL?) {
        lock.lock()
        defer { lock.unlock() }
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        do {
            let keptName = keptURL.map { fileURL(for: $0).lastPathComponent }
            for copy in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            where copy.lastPathComponent != keptName {
                removeItem(at: copy)
            }
        } catch {
            Logger.shared.error("[WorkingCopyStore] can't list the kept copies: \(error)")
        }
    }

    // MARK: - Private Variables

    /// Shared by the copies of this value. Saving goes through a temporary file in the directory, which
    /// ``removeAll(except:)`` must not take away.
    private let lock = NSLock()
}

// MARK: - Private Methods

private extension WorkingCopyStore {
    /// Named after a hash: an address can be longer than a file name may be.
    func fileURL(for url: URL) -> URL {
        let hash = HexEncoding.lowercase(SHA256Hasher.hash(Array(url.absoluteString.utf8)))
        return directory.appendingPathComponent(hash, isDirectory: false)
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
