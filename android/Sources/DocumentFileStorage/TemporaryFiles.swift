import Foundation

/// Single files in folders of the app's cache: a copy another app reads, or one the app reads from another app.
public enum TemporaryFiles {
    // MARK: - Public Methods

    /// Writes `contents` to a file in `folder` and deletes what the folder had before.
    ///
    /// - Parameters:
    ///   - name: Another app may have chosen it, so it can be anything; the file always lands in `folder`.
    ///   - caches: The folder that holds `folder`.
    public static func replace(
        in folder: String,
        name: String,
        contents: Data,
        caches: URL = .cachesDirectory
    ) throws -> URL {
        let directory = caches.appendingPathComponent(folder, isDirectory: true)
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent(fileName(from: name), isDirectory: false)
        try contents.write(to: file)
        return file
    }
}

// MARK: - Private Methods

private extension TemporaryFiles {
    /// `name` without what would make it a path, or no file at all.
    static func fileName(from name: String) -> String {
        let flat = name.replacingOccurrences(of: "/", with: "_")
        let isFile = !flat.isEmpty && flat != "." && !flat.hasPrefix("..")
        return isFile ? flat : "_" + flat
    }
}
