import CoreUtilities
import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if os(Android)
import SkipFuse
#endif

/// What the device is and runs, for support emails.
public enum DeviceInfo {
    /// The system with its version, such as "iOS 26.1" or "Android 16".
    @MainActor public static var system: String {
        #if os(Android)
        let release = buildField { try AnyDynamicObject(forStaticsOfClassName: "android.os.Build$VERSION").RELEASE }
        return ["Android", release].filter { !$0.isEmpty }.joined(separator: " ")
        #elseif canImport(UIKit)
        return UIDevice.current.systemName + " " + UIDevice.current.systemVersion
        #else
        return ProcessInfo.processInfo.operatingSystemVersionString
        #endif
    }

    /// The hardware model, such as "iPhone17,3" or "Pixel 9"; the iOS simulator reports the one it simulates.
    public static var model: String {
        #if os(Android)
        return buildField { try AnyDynamicObject(forStaticsOfClassName: "android.os.Build").MODEL }
        #else
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated
        }
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafeBytes(of: &systemInfo.machine) { Array($0.prefix { $0 != 0 }) }
        return String(bytes: machine, encoding: .utf8) ?? ""
        #endif
    }
}

// MARK: - Private Methods

#if os(Android)
private extension DeviceInfo {
    /// Empty when Java can't be asked: the email only loses a detail.
    static func buildField(_ read: () throws -> String?) -> String {
        do {
            return try read() ?? ""
        } catch {
            CoreUtilities.Logger.shared.warning("[DeviceInfo] Reading android.os.Build failed: \(error)")
            return ""
        }
    }
}
#endif

/// The app coming back to the foreground.
public enum AppForeground {
    /// Yields each time the app is about to enter the foreground, until the calling task is cancelled.
    ///
    /// On Android it ends at once: SkipUI posts no such notification.
    @MainActor
    public static func entries() -> AsyncStream<Void> {
        #if os(Android)
        AsyncStream { $0.finish() }
        #else
        NotificationCenter.default.events(named: UIApplication.willEnterForegroundNotification)
        #endif
    }
}
