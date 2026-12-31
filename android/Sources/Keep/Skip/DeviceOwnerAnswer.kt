package keep.module

import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner

/// One prompt of `BiometricPrompt` and its answer, given exactly once: whoever waits for it can't unlock otherwise.
///
/// `BiometricPrompt` stays silent when its activity is destroyed, and a prompt that the system never showed is only
/// logged. Both end here without an answer (`NO_ANSWER`), the second when the activity comes back after it was left.
///
/// `onResult` gets 0 when the owner authenticated, a `BiometricPrompt.ERROR_…`, or `NO_ANSWER`.
internal class DeviceOwnerAnswer(
    private val activity: FragmentActivity,
    /// Whether leaving the activity ends the prompt. If not, its PIN screen is what the activity was left for.
    private val endsWhenLeft: Boolean,
    private val onResult: (Int) -> Unit
) : BiometricPrompt.AuthenticationCallback(), DefaultLifecycleObserver {
    private val prompt = BiometricPrompt(activity, ContextCompat.getMainExecutor(activity), this)
    private var hasAnswered = false
    private var wasStopped = false

    fun ask(info: BiometricPrompt.PromptInfo) {
        prompt.authenticate(info)
        // Adding an observer replays the states up to the current one, so only after the prompt is up.
        activity.lifecycle.addObserver(this)
    }

    override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) = answer(0)

    override fun onAuthenticationError(errorCode: Int, errString: CharSequence) = answer(errorCode)

    override fun onStop(owner: LifecycleOwner) {
        wasStopped = true
    }

    override fun onStart(owner: LifecycleOwner) {
        if (wasStopped && endsWhenLeft) end("the app was left and opened again")
    }

    override fun onResume(owner: LifecycleOwner) {
        if (!wasStopped || endsWhenLeft || hasAnswered) return
        wasStopped = false
        // The PIN screen's answer arrives around now; only a prompt that stays silent is ended.
        Handler(Looper.getMainLooper()).postDelayed({
            if (activity.lifecycle.currentState == Lifecycle.State.RESUMED) end("the PIN screen gave no answer")
        }, PIN_SCREEN_ANSWER_MILLIS)
    }

    override fun onDestroy(owner: LifecycleOwner) = end("the activity was destroyed")

    private fun end(reason: String) {
        if (hasAnswered) return
        Log.e("Keep", "[AppLock] The prompt ended without an answer: $reason")
        answer(NO_ANSWER)
        prompt.cancelAuthentication()
    }

    private fun answer(code: Int) {
        if (hasAnswered) return
        hasAnswered = true
        activity.lifecycle.removeObserver(this)
        onResult(code)
    }

    private companion object {
        /// No code of `BiometricPrompt`, whose errors are positive.
        const val NO_ANSWER = -1
        const val PIN_SCREEN_ANSWER_MILLIS = 1000L
    }
}
