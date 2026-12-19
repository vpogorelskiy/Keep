import Combine
import Foundation
import StorageApi

/// Takes `.keep` files opened from outside the app (iCloud link, Files, AirDrop, Mail) and decides what
/// to show for them before anything is replaced.
@MainActor
public protocol IncomingFileHandling: AnyObject {
    /// Whether the incoming-file sheet has something to show.
    var isActive: Bool { get }
    var isActivePublisher: AnyPublisher<Bool, Never> { get }
    /// The name of a space that arrived again while already in use, for an "up to date" toast.
    var upToDatePublisher: AnyPublisher<String, Never> { get }
    /// Why opening the chosen file failed.
    var openErrorPublisher: AnyPublisher<DocumentOpenError?, Never> { get }

    /// Starts working out what the file is. A file arriving while another is handled replaces it.
    func handle(url: URL)
    /// Closes the sheet without changing anything.
    func dismiss()
    func clearOpenError()
}
