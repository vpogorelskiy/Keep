import Foundation

/// The part of an error that may leave the device in an error report.
///
/// Its domain and code, plus the app's own metadata (layer, entity type, operation).
///
/// The error's `userInfo` is dropped. It can hold a file path (and with it the space's name), a stored value that
/// couldn't be decoded, or other text from the user's data, and the app promises never to send those.
public struct ReportableError {
    // MARK: - Public Variables

    public let nsError: NSError

    // MARK: - Constructors

    public init(
        _ error: Error,
        metadata: [String: String]
    ) {
        let original = error as NSError
        nsError = NSError(domain: original.domain, code: original.code, userInfo: metadata)
    }
}
