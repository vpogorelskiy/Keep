package keep.module

import android.Manifest
import android.os.Build
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner

/// Android's prompt for notifications and its answer, given exactly once: 1 allowed, 0 not allowed, or -1 when the
/// activity went away under the prompt.
internal class NotificationPermissionPrompt(
    private val activity: ComponentActivity,
    private val onResult: (Int) -> Unit
) : DefaultLifecycleObserver {
    private var hasAnswered = false
    private val launcher = activity.activityResultRegistry.register(
        "keep.notifications.${java.util.UUID.randomUUID()}",
        ActivityResultContracts.RequestPermission()
    ) { isGranted -> answer(if (isGranted) 1 else 0) }

    fun show() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return answer(1)
        activity.lifecycle.addObserver(this)
        try {
            launcher.launch(Manifest.permission.POST_NOTIFICATIONS)
        } catch (error: Exception) {
            // The caller answers for it; the end of the activity must not answer again.
            close()
            throw error
        }
    }

    override fun onDestroy(owner: LifecycleOwner) = answer(-1)

    private fun answer(code: Int) {
        if (hasAnswered) return
        close()
        onResult(code)
    }

    private fun close() {
        hasAnswered = true
        activity.lifecycle.removeObserver(this)
        launcher.unregister()
    }
}
