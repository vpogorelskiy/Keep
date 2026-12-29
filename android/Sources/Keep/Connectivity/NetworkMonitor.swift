#if SKIP
import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import Foundation

/// Android's report of the network the app would use, called from native Swift by `AndroidConnectivityService`.
public final class NetworkMonitor: @unchecked Sendable {
    public init() {}

    /// Reports whether there is a network now, then every change, on a background thread. Returns why it can't,
    /// or nil.
    public func start(onChange: @escaping (Bool) -> Void) -> String? {
        do {
            let context = ProcessInfo.processInfo.androidContext.applicationContext
            guard let manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager else {
                return "No connectivity manager"
            }
            // The callback says nothing until a network appears.
            onChange(manager.activeNetwork != nil)
            manager.registerDefaultNetworkCallback(NetworkCallback(report: onChange))
            return nil
        } catch {
            return (error as? ErrorException)?.cause?.toString() ?? "\(error)"
        }
    }
}

private final class NetworkCallback: ConnectivityManager.NetworkCallback {
    private let report: (Bool) -> Void

    init(report: @escaping (Bool) -> Void) {
        self.report = report
        super.init()
    }

    override func onAvailable(network: Network) {
        report(true)
    }

    override func onLost(network: Network) {
        report(false)
    }
}
#endif
