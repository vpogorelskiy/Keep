import Foundation

// iCloud only: there is no ubiquity container outside Apple platforms.
#if canImport(Darwin)
/// Resolves paths inside the app’s iCloud Documents container (`Files` → `iCloud Drive` → app).
public enum AutomergeUbiquityPaths {
    /// Creates `Documents` inside the ubiquity container if needed. Returns `nil` when iCloud is unavailable.
    public static func ubiquityDocumentsDirectory(fileManager: FileManager = .default) -> URL? {
        guard let identifier = AutomergeICloudConfiguration.containerIdentifier,
              let container = fileManager.url(forUbiquityContainerIdentifier: identifier) else {
            return nil
        }
        let documents = container.appendingPathComponent("Documents", isDirectory: true)
        do {
            try fileManager.createDirectory(at: documents, withIntermediateDirectories: true)
            return documents
        } catch {
            return nil
        }
    }
}
#endif
