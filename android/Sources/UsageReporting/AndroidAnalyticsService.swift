import Analytics
import CoreUtilities
import Foundation

/// Usage statistics and crash reports on Android, only with the user's consent (ADR 0050, 0093).
///
/// Firebase starts the first time collection is turned on, never before: starting it already registers an installation
/// with Google. Until then, and after sharing is turned off, events and errors are dropped.
///
/// A failure in here is only logged. Tracking it would come back to this service.
public final class AndroidAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Constructors

    public init(sdk: any ReportingSDK) {
        self.sdk = sdk
    }

    // MARK: - Public Methods

    public func track(_ event: AnalyticsEvent) {
        guard isCollecting else { return }
        Logger.shared.debug("[Analytics] Log event: \(event.name); Parameters: \(event.parameters)")
        attempt("log \(event.name)") {
            try sdk.logEvent(event.name, parameters: event.parameters)
        }
    }

    public func recordError(_ error: Error, metadata: [String: String]) {
        Logger.shared.debug("[Analytics] recordError: \(error); metadata: \(metadata)")
        guard isCollecting else { return }
        // Never the error's own description or `userInfo`: they can hold the user's data.
        let reportable = ReportableError(error, metadata: metadata).nsError
        let report = ErrorReport(domain: reportable.domain, code: reportable.code, metadata: metadata)
        attempt("record an error") {
            try sdk.record(report)
        }
    }

    /// One switch for statistics and crash reports, following the user's answer to "Share usage statistics".
    ///
    /// Called only by `AnalyticsConsentController`, on the main actor, so two calls never overlap. The lock guards what
    /// `track` and `recordError` read on any thread.
    public func setCollectionEnabled(_ enabled: Bool) {
        if enabled {
            turnOn()
        } else {
            turnOff()
        }
    }

    // MARK: - Private Variables

    private let sdk: any ReportingSDK
    private let lock = NSLock()
    private var collecting = false
    /// Used only by `setCollectionEnabled`.
    private var isStarted = false
    /// Turning sharing off couldn't delete everything. Used only by `setCollectionEnabled`.
    private var hasLeftovers = false
}

// MARK: - Private Methods

private extension AndroidAnalyticsService {
    var isCollecting: Bool {
        lock.withLock { collecting }
    }

    func setCollecting(_ value: Bool) {
        lock.withLock { collecting = value }
    }

    func turnOn() {
        guard sdk.hasConfiguration else {
            Logger.shared.info("[Analytics] no Firebase config in this build; analytics stays off")
            return
        }
        // Or data from before the user turned sharing off would be sent now.
        if hasLeftovers { discard() }
        guard !hasLeftovers else { return }
        if !isStarted {
            Logger.shared.info("[Analytics] starting Firebase after consent")
            guard attempt("start Firebase", { try sdk.start() }) else { return }
            isStarted = true
        }
        guard attempt("turn collection on", { try sdk.setCollectionEnabled(true) }) else { return }
        setCollecting(true)
    }

    func turnOff() {
        // First of all, so nothing is added to what is deleted below.
        setCollecting(false)
        if isStarted {
            attempt("turn collection off") { try sdk.setCollectionEnabled(false) }
        }
        discard()
    }

    func discard() {
        let isDone = if isStarted {
            attempt("discard unsent data") { try sdk.discardUnsentData() }
        } else {
            // Firebase of an earlier launch may have left files, such as reports it had no network for.
            attempt("delete what Firebase stored") { try sdk.deleteStoredData() }
        }
        hasLeftovers = !isDone
    }

    /// Whether `work` succeeded; a failure is logged.
    @discardableResult
    func attempt(_ what: String, _ work: () throws -> Void) -> Bool {
        do {
            try work()
            return true
        } catch {
            Logger.shared.error("[Analytics] couldn't \(what): \(error)")
            return false
        }
    }
}
