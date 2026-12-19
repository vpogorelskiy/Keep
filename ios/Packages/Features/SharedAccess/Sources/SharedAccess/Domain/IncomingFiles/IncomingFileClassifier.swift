import Foundation
import StorageApi

/// How much of the data on this device opening a file would replace. The counts are nil when they
/// couldn't be read: the sheets then still warn, without numbers.
public struct LocalDataImpact: Equatable, Sendable {
    // MARK: - Public Variables

    public let transactions: Int?
    public let accounts: Int?

    /// The counts couldn't be read.
    public static let unknown = LocalDataImpact(transactions: nil, accounts: nil)

    /// Known to hold no transactions: nothing worth a warning.
    var isEmpty: Bool { transactions == 0 }

    // MARK: - Constructors

    public init(
        transactions: Int?,
        accounts: Int?
    ) {
        self.transactions = transactions
        self.accounts = accounts
    }
}

/// A space file handed to the app, as the sheets describe it.
struct IncomingSpace: Equatable, Sendable {
    let url: URL
    let name: String
    /// The owner's name as iCloud reports it; nil when iCloud reports none or you are the owner.
    let ownerName: PersonNameComponents?
    let modificationDate: Date?
}

/// What opening an incoming `.keep` file means for this device, decided before anything is shown.
///
/// Owner, role and permission come from iCloud only. Opening a file never merges it with local data.
/// `impact` is nil when the local space is known to be empty.
enum IncomingFileCase: Equatable, Sendable {
    /// The file the app is already linked to.
    case alreadyActive(spaceName: String)
    /// Sharing is on and another shared file arrives: switching keeps the current one in iCloud.
    case switchShared(IncomingSpace, currentSpaceName: String)
    /// Someone else's shared file (or one whose role iCloud hasn't reported yet): join it.
    case join(IncomingSpace, impact: LocalDataImpact?)
    /// Your own shared file, opened on another device: use it on this one.
    case useSharedAsOwner(IncomingSpace, impact: LocalDataImpact?)
    /// Your own iCloud file that isn't shared.
    case useOwnFile(IncomingSpace, impact: LocalDataImpact?)
    /// A plain copy (AirDrop, Mail, Send Copy, On My iPhone): it won't sync. Shared files never become
    /// a copy here; they get Join, Switch or the View only sheet. `leavesSharedSpace` names the shared
    /// space this device stops using.
    case copy(IncomingSpace, impact: LocalDataImpact?, leavesSharedSpace: String?)
    /// A file shared with you as View only: Keep can't join it, only open a copy.
    case viewOnlyShare(IncomingSpace, impact: LocalDataImpact?)
    case unreadable(spaceName: String)
    case newerFormat(spaceName: String)
}

/// Decides `IncomingFileCase` from what iCloud and the file report.
enum IncomingFileClassifier {
    /// - Parameters:
    ///   - linkedSpaceName: the shared space the app is linked to, nil when sharing is off.
    ///   - localData: the data on this device; `.unknown` when it couldn't be counted.
    static func classify(
        _ facts: SpaceFileFacts,
        linkedSpaceName: String?,
        localData: LocalDataImpact
    ) -> IncomingFileCase {
        switch facts.content {
        case .unreadable: return .unreadable(spaceName: facts.spaceName)
        case .newerFormat: return .newerFormat(spaceName: facts.spaceName)
        case .readable: break
        }
        if facts.isActiveFile {
            return .alreadyActive(spaceName: facts.spaceName)
        }
        let space = IncomingSpace(
            url: facts.url,
            name: facts.spaceName,
            ownerName: facts.role == .owner ? nil : facts.ownerName,
            modificationDate: facts.modificationDate
        )
        let impact = localData.isEmpty ? nil : localData
        if facts.isShared {
            // The owner can always edit, so View only means someone else's share, whatever the role says.
            if facts.permission == .viewOnly {
                return .viewOnlyShare(space, impact: impact)
            }
            if let linkedSpaceName {
                return .switchShared(space, currentSpaceName: linkedSpaceName)
            }
            return facts.role == .owner ? .useSharedAsOwner(space, impact: impact) : .join(space, impact: impact)
        }
        if facts.isInICloud {
            return .useOwnFile(space, impact: impact)
        }
        return .copy(space, impact: impact, leavesSharedSpace: linkedSpaceName)
    }
}
