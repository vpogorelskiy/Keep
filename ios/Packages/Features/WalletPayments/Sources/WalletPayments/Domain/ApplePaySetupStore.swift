import CoreUtilities
import Foundation

/// How far the user got with setting up Apple Pay logging, on this device.
///
/// Shortcuts' own state can't be read: "added" and "automation opened" only say the user tapped the
/// button. "Tested" and "first payment" are real: a run of the intent reached the app.
public struct ApplePaySetupProgress: Codable, Equatable, Sendable {
    // MARK: - Public Variables

    /// Add shortcut was tapped (the iCloud link opened).
    public var shortcutAddedAt: Date?
    /// The shortcut ran by hand (the setup check), so Shortcuts has the permission to run it.
    public var shortcutTestedAt: Date?
    /// Turn on automation was tapped (the Automation page opened).
    public var automationOpenedAt: Date?
    /// The first payment became a draft.
    public var firstPaymentAt: Date?

    // MARK: - Constructors

    public init(
        shortcutAddedAt: Date? = nil,
        shortcutTestedAt: Date? = nil,
        automationOpenedAt: Date? = nil,
        firstPaymentAt: Date? = nil
    ) {
        self.shortcutAddedAt = shortcutAddedAt
        self.shortcutTestedAt = shortcutTestedAt
        self.automationOpenedAt = automationOpenedAt
        self.firstPaymentAt = firstPaymentAt
    }
}

/// The setup steps the app can record. Each keeps the first time it happened.
public enum ApplePaySetupStep: Sendable {
    case shortcutAdded
    case shortcutTested
    case automationOpened
    case firstPayment
}

public protocol ApplePaySetupStoring: AnyObject, Sendable {
    var progress: ApplePaySetupProgress { get }
    /// Streams `progress`: the current one first, then it after every change (a run of the intent
    /// changes it while the app runs).
    func progressUpdates() -> AsyncStream<ApplePaySetupProgress>
    /// Records a step the first time; later calls keep the first date.
    func record(
        _ step: ApplePaySetupStep,
        at date: Date
    )
}

/// `ApplePaySetupStoring` in `UserDefaults`, as JSON under one key. Device-only: the shortcut and
/// its automation live on this phone.
public final class ApplePaySetupStore: ApplePaySetupStoring, @unchecked Sendable {
    // MARK: - Public Variables

    public var progress: ApplePaySetupProgress {
        lock.withLock { Self.load(from: userDefaults) }
    }

    public func progressUpdates() -> AsyncStream<ApplePaySetupProgress> {
        progressBroadcast.updates()
    }

    // MARK: - Constructors

    public init(userDefaults: UserDefaultsStorageProtocol) {
        self.userDefaults = userDefaults
        self.progressBroadcast = ValueBroadcast(Self.load(from: userDefaults))
    }

    // MARK: - Public Methods

    public func record(
        _ step: ApplePaySetupStep,
        at date: Date
    ) {
        let updated: ApplePaySetupProgress? = lock.withLock {
            var progress = Self.load(from: userDefaults)
            let path = Self.keyPath(of: step)
            guard progress[keyPath: path] == nil else { return nil }
            progress[keyPath: path] = date
            save(progress)
            return progress
        }
        if let updated {
            progressBroadcast.send(updated)
        }
    }

    // MARK: - Private Variables

    private let userDefaults: UserDefaultsStorageProtocol
    private let progressBroadcast: ValueBroadcast<ApplePaySetupProgress>
    private let lock = NSLock()

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[ApplePaySetup]"
    }
}

// MARK: - Private Methods

private extension ApplePaySetupStore {
    static func keyPath(of step: ApplePaySetupStep) -> WritableKeyPath<ApplePaySetupProgress, Date?> {
        switch step {
        case .shortcutAdded: \.shortcutAddedAt
        case .shortcutTested: \.shortcutTestedAt
        case .automationOpened: \.automationOpenedAt
        case .firstPayment: \.firstPaymentAt
        }
    }

    /// Unreadable data is logged and starts over.
    ///
    /// The screen then shows the steps as not done, and the next run of the intent ticks "tested" again.
    static func load(from userDefaults: UserDefaultsStorageProtocol) -> ApplePaySetupProgress {
        guard let data: Data = userDefaults.value(forKey: .applePaySetup) else { return ApplePaySetupProgress() }
        do {
            return try JSONDecoder().decode(ApplePaySetupProgress.self, from: data)
        } catch {
            Logger.shared.error("\(Constants.logTag) Stored setup progress can't be read; starting over: \(error)")
            return ApplePaySetupProgress()
        }
    }

    func save(_ progress: ApplePaySetupProgress) {
        do {
            userDefaults.set(try JSONEncoder().encode(progress), forKey: .applePaySetup)
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't store the setup progress: \(error)")
        }
    }
}
