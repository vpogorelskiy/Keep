import Foundation
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

/// The file name and extension of the Automerge document on disk.
public enum AutomergeDocumentFileNaming {
    public static let fileExtension = "keep"

    public static let defaultBaseFileName = "keep"

    public static var defaultDocumentFileName: String {
        "\(defaultBaseFileName).\(fileExtension)"
    }

    /// Returns `name` with the document extension appended, without trimming or checking it.
    ///
    /// Use ``sanitizedDocumentFileName(preferred:)`` for a name the user typed.
    public static func customDocumentFileName(name: String) -> String {
        "\(name).\(fileExtension)"
    }

    /// Returns `preferred`, trimmed, with the document extension appended when it is missing.
    ///
    /// An empty name becomes the default file name.
    public static func sanitizedDocumentFileName(preferred: String) -> String {
        let trimmed = preferred.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = ".\(fileExtension)"
        let base = trimmed.isEmpty ? defaultDocumentFileName : trimmed
        return base.hasSuffix(suffix) ? base : "\(base)\(suffix)"
    }
}

#if canImport(UniformTypeIdentifiers)
@available(iOS 14.0, macOS 11.0, *)
extension UTType {
    /// The uniform type of a Keep document.
    public static var keepDocument: UTType {
        keepDocumentIdentifier(in: .main).flatMap { UTType($0) }
            ?? UTType(filenameExtension: AutomergeDocumentFileNaming.fileExtension)
            ?? .data
    }

    /// The type identifier the app exports for `.keep` documents.
    ///
    /// It is `KEEP_DOCUMENT_TYPE` in `Config/Shared.xcconfig`, which Info.plist passes on as `KeepDocumentType`.
    public static func keepDocumentIdentifier(in bundle: Bundle) -> String? {
        bundle.buildSettingValue(forKey: "KeepDocumentType")
    }
}
#endif
