import Analytics
import CoreUtilities
import DocumentFileStorage
import FactoryKit
import Foundation
import SwiftUI

/// Shows Android's share sheet for a file while `isPresented` is `true`.
///
/// Android doesn't say what the user did there, so `onComplete` always gets `false`.
struct ShareSheetView: View {
    // MARK: - Public Variables

    let fileURL: URL
    @Binding var isPresented: Bool
    let onComplete: (Bool) -> Void

    // MARK: - UI Structure

    var body: some View {
        Color.clear
            .onChange(of: isPresented, initial: true) { _, isPresented in
                guard isPresented else { return }
                Task { await share() }
            }
    }

    // MARK: - Private Variables

    @State private var sharer = FileSharer()
    private var access: DocumentAccess { Container.shared.documentAccess() }

    // MARK: - Constants

    private enum Constants {
        /// The folder `res/xml/shared_files.xml` lets other apps read.
        static let folder = "shared"
    }
}

// MARK: - Private Methods

private extension ShareSheetView {
    func share() async {
        defer {
            onComplete(false)
            isPresented = false
        }
        do {
            let copy = try await makeCopy()
            let type = copy.pathExtension.lowercased() == "csv" ? "text/csv" : "application/octet-stream"
            if let failure = sharer.share(copy.path, type: type) {
                report(FileSharingError.notShown(failure))
            }
        } catch {
            report(error)
        }
    }

    /// Copies the file to where other apps may read it, in place of the one shared before.
    ///
    /// The other app reads it later, so it can't be deleted when the sheet closes.
    func makeCopy() async throws -> URL {
        let isDocument = !fileURL.isFileURL
        let contents = isDocument ? try await access.read(fileURL) : try Data(contentsOf: fileURL)
        let documentName = isDocument ? try await access.metadata(of: fileURL).name : nil
        return try TemporaryFiles.replace(
            in: Constants.folder,
            name: documentName ?? fileURL.lastPathComponent,
            contents: contents
        )
    }

    func report(_ error: Error) {
        CoreUtilities.Logger.shared.error("[ShareSheetView] sharing the file failed: \(error)")
        Container.shared.analyticsService().trackError(layer: .presentation, error: error, operation: .open)
    }
}

enum FileSharingError: Error {
    case notShown(String)
}

/// Single files in folders of the app's cache.
enum TemporaryFiles {
    /// Writes `contents` to a file in `folder` and deletes what the folder had before.
    static func replace(
        in folder: String,
        name: String,
        contents: Data
    ) throws -> URL {
        let directory = URL.cachesDirectory.appendingPathComponent(folder, isDirectory: true)
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Another app chose the name: without separators it can't leave the folder.
        let safeName = name.replacingOccurrences(of: "/", with: "_")
        let file = directory.appendingPathComponent(safeName.hasPrefix("..") ? "_" + safeName : safeName)
        try contents.write(to: file)
        return file
    }
}
