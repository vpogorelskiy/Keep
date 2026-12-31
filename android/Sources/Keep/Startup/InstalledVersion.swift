#if SKIP
import Foundation

/// The version of the installed app, from its package.
public final class InstalledVersion: @unchecked Sendable {
    public init() {}

    /// The version name, such as "1.0.0".
    public func name() -> String {
        let context = ProcessInfo.processInfo.androidContext
        return context.packageManager.getPackageInfo(context.packageName, 0).versionName ?? ""
    }

    /// The version code: the build number.
    public func build() -> String {
        let context = ProcessInfo.processInfo.androidContext
        return "\(context.packageManager.getPackageInfo(context.packageName, 0).longVersionCode)"
    }
}
#endif
