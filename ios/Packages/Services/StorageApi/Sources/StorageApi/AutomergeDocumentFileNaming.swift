import Foundation

/// The file name and extension of the Automerge document on disk.
public enum AutomergeDocumentFileNaming {
    // MARK: - Public Variables

    public static let fileExtension = "keep"

    public static let defaultBaseFileName = "keep"

    public static var defaultDocumentFileName: String {
        "\(defaultBaseFileName).\(fileExtension)"
    }

    // MARK: - Public Methods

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

    /// The type identifier the app exports for `.keep` documents, or `nil` when the bundle has none.
    ///
    /// It is `KEEP_DOCUMENT_TYPE` in `Config/Shared.xcconfig`, which Info.plist passes on as `KeepDocumentType`.
    /// Always `nil` on Android, where apps don't declare document types.
    public static func typeIdentifier(in bundle: Bundle) -> String? {
        #if os(Android)
        nil
        #else
        bundle.buildSettingValue(forKey: Constants.typeIdentifierKey)
        #endif
    }

    // MARK: - Constants

    private enum Constants {
        static let typeIdentifierKey = "KeepDocumentType"
    }
}
