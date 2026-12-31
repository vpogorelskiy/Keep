package keep.module

import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner

/// One prompt of `BiometricPrompt` and its answer, given exactly once: whoever waits for it can't unlock otherwise.
///
/// `BiometricPrompt` stays silent when its activity is destroyed, and a prompt that the system never showed is only
/// logged. Both count as cancelled here, the second when the activity comes back.
///
/// `onResult` gets 0 when the owner authenticated, otherwise a `BiometricPrompt.ERROR_…`.
internal class DeviceOwnerAnswer(
    private val activity: FragmentActivity,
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
        if (wasStopped && endsWhenLeft) cancel()
    }

    override fun onDestroy(owner: LifecycleOwner) = cancel()

    private fun cancel() {
        if (hasAnswered) return
        answer(BiometricPrompt.ERROR_CANCELED)
        prompt.cancelAuthentication()
    }

    private fun answer(code: Int) {
        if (hasAnswered) return
        hasAnswered = true
        activity.lifecycle.removeObserver(this)
        onResult(code)
    }
}
