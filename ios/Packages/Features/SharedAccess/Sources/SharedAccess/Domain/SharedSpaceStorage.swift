/// Where shared spaces are kept, which decides what the Shared access screens offer and say.
public enum SharedSpaceStorage: Equatable, Sendable {
    /// iCloud Drive: the app creates the file in its own folder, invites people, and knows the owner.
    case iCloudDrive
    /// A file the user picks in another app's storage, such as Google Drive. People are invited in that app.
    case pickedFile
}
