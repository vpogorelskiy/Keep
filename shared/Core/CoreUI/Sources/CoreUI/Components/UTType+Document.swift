#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers

public extension UTType {
    /// The type of a document the app exports, by its identifier, else by its file extension.
    ///
    /// Falls back to ``UTType/data`` when neither names a type the system knows.
    static func document(
        identifier: String?,
        fileExtension: String
    ) -> UTType {
        identifier.flatMap { UTType($0) } ?? UTType(filenameExtension: fileExtension) ?? .data
    }
}
#endif
