#if SKIP
import Foundation

/// Firebase's Kotlin SDK, called from native Swift.
///
/// `FirebaseReporting.kt` has the calls; here an exception becomes a text. Every function returns why it failed, or nil.
public final class FirebaseBridge: @unchecked Sendable {
    public init() {}

    public func hasConfiguration() -> Bool {
        FirebaseReporting.hasConfiguration(context)
    }

    public func start() -> String? {
        do {
            FirebaseReporting.start(context)
            return nil
        } catch {
            return reason(error)
        }
    }

    public func setCollectionEnabled(_ enabled: Bool) -> String? {
        do {
            FirebaseReporting.setCollectionEnabled(context, enabled)
            return nil
        } catch {
            return reason(error)
        }
    }

    public func discardUnsentData() -> String? {
        do {
            FirebaseReporting.discardUnsentData(context)
            return nil
        } catch {
            return reason(error)
        }
    }

    public func deleteStoredData() -> String? {
        do {
            FirebaseReporting.deleteStoredData(context)
            return nil
        } catch {
            return reason(error)
        }
    }

    public func logEvent(_ name: String, parameters: [String: String]) -> String? {
        do {
            FirebaseReporting.logEvent(context, name, parameters.kotlin())
            return nil
        } catch {
            return reason(error)
        }
    }

    public func recordError(_ domain: String, code: Int64, metadata: [String: String]) -> String? {
        do {
            FirebaseReporting.recordError(domain, code, metadata.kotlin())
            return nil
        } catch {
            return reason(error)
        }
    }

    private var context: android.content.Context {
        ProcessInfo.processInfo.androidContext.applicationContext
    }

    private func reason(_ error: Error) -> String {
        (error as? ErrorException)?.cause?.toString() ?? "\(error)"
    }
}
#endif
