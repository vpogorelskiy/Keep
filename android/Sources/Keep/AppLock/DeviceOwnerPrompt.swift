#if SKIP
import android.app.KeyguardManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.fragment.app.FragmentActivity
import Foundation
import SwiftUI

/// Android's prompt for a fingerprint, a face or the screen lock, called from native Swift.
///
/// `DeviceOwnerAnswer` (Sources/Keep/Skip/DeviceOwnerAnswer.kt) reports how a prompt ended.
public final class DeviceOwnerPrompt: @unchecked Sendable {
    public init() {}

    /// What the prompt can ask for: "none" (the device has no screen lock), "screenLock", "fingerprint", "face" or
    /// "biometrics"; `AppLockAvailability(deviceOwnerMethod:)` reads it. Any other text says why that isn't known.
    public func method() -> String {
        do {
            let context = ProcessInfo.processInfo.androidContext.applicationContext
            guard let keyguard = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager else {
                return "No keyguard service"
            }
            // Swiping isn't a lock and a SIM's PIN isn't the owner's.
            guard keyguard.isDeviceSecure() else { return "none" }
            guard BiometricManager.from(context).canAuthenticate(Self.biometrics) == BiometricManager.BIOMETRIC_SUCCESS else {
                return "screenLock"
            }
            // Android doesn't say which kind is set up, only which sensors there are.
            let packages = context.packageManager
            let hasFingerprint = packages.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)
            let hasFace = packages.hasSystemFeature("android.hardware.biometrics.face")
            let hasIris = packages.hasSystemFeature("android.hardware.biometrics.iris")
            if hasFingerprint && !hasFace && !hasIris { return "fingerprint" }
            if hasFace && !hasFingerprint && !hasIris { return "face" }
            return "biometrics"
        } catch {
            return Self.text(of: error)
        }
    }

    /// Before Android 11 the PIN, pattern or password is asked for on a screen of its own, which stops the app.
    public func isScreenOfItsOwn() -> Bool {
        Build.VERSION.SDK_INT < Build.VERSION_CODES.R
    }

    /// Shows the prompt. `onResult` runs once: 0 when the owner authenticated, an error code of
    /// `BiometricPrompt`, or -1 when the prompt ended without an answer. Returns why the prompt couldn't be shown, or nil when it is showing.
    public func show(_ reason: String, onResult: @escaping (Int) -> Void) -> String? {
        do {
            guard let activity = UIApplication.shared.androidActivity as? FragmentActivity else {
                return "The app has no activity"
            }
            // BiometricPrompt only logs this and never calls back.
            guard !activity.supportFragmentManager.isStateSaved else { return "The activity is stopped" }
            let info = BiometricPrompt.PromptInfo.Builder()
                // The title has one line and scrolls when it's longer; the description wraps.
                .setTitle(activity.applicationInfo.loadLabel(activity.packageManager))
                .setDescription(reason)
                .setAllowedAuthenticators(Self.biometrics | BiometricManager.Authenticators.DEVICE_CREDENTIAL)
                // A recognised face is enough, as with Face ID.
                .setConfirmationRequired(false)
                .build()
            DeviceOwnerAnswer(activity, !isScreenOfItsOwn(), onResult).ask(info)
            return nil
        } catch {
            return Self.text(of: error)
        }
    }

    /// Class 2 and better. Not only class 3: this lock guards no key, and before Android 11 the screen lock can't be
    /// combined with class 3.
    private static let biometrics = BiometricManager.Authenticators.BIOMETRIC_WEAK

    private static func text(of error: Error) -> String {
        "Failed: " + ((error as? ErrorException)?.cause?.toString() ?? "\(error)")
    }
}
#endif
