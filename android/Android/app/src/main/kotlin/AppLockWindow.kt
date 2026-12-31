package keep.module

import android.graphics.Color
import android.os.Build
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.view.inspector.WindowInspector
import androidx.activity.ComponentActivity
import androidx.activity.ComponentDialog
import androidx.activity.addCallback
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionContext
import androidx.compose.runtime.MonotonicFrameClock
import androidx.compose.runtime.PausableMonotonicFrameClock
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.InternalComposeUiApi
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.AndroidUiDispatcher
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.createLifecycleAwareWindowRecomposer
import androidx.core.view.WindowCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import skip.ui.ComposeContext

/// App lock's window over one activity: the lock screen or the privacy cover (ADR 0090).
///
/// It is a dialog of its own, because SkipUI draws every sheet, full-screen cover and alert in a dialog above the root
/// view, and a later window lies over an earlier one. So that none can come after it, the content's recomposition stands
/// still while the window is up: a sheet that becomes due meanwhile is only made after the unlock.
///
/// Everything here fails closed. The content is hidden before the window is made and shown again only when the app is
/// unlocked. Sheets that are already open are windows of their own, which only the lock's window covers: it can fail to
/// show just when the activity is going away, and they go with it.
internal class AppLockWindow(private val activity: ComponentActivity) : DefaultLifecycleObserver {
    private val lock = KeepAppLock.shared
    private val contentClock = PausableMonotonicFrameClock(
        checkNotNull(AndroidUiDispatcher.CurrentThread[MonotonicFrameClock]) { "Compose's dispatcher has a frame clock" }
    )
    private var dialog: ComponentDialog? = null

    /// Runs the activity's content, sheets and dialogs included; pass it to `setContent`.
    @OptIn(InternalComposeUiApi::class)
    val contentRecomposer: CompositionContext = activity.window.decorView.createLifecycleAwareWindowRecomposer(
        AndroidUiDispatcher.CurrentThread + contentClock,
        activity.lifecycle
    )

    /// Shows the lock if it's due and follows it and the activity from now on. Call it in `onCreate`, after `setContent`.
    fun attach() {
        current = this
        lock.start { current?.update() }
        update()
        activity.lifecycle.addObserver(this)
    }

    override fun onStart(owner: LifecycleOwner) {
        current = this
        update()
    }

    override fun onResume(owner: LifecycleOwner) {
        current = this
        lock.activityDidResume()
        update()
    }

    override fun onPause(owner: LifecycleOwner) {
        // A second activity in front has taken over: this one leaving isn't the app leaving.
        if (current === this) lock.activityDidPause()
    }

    override fun onStop(owner: LifecycleOwner) {
        if (current === this) lock.activityDidStop()
    }

    override fun onDestroy(owner: LifecycleOwner) {
        if (current === this) current = null
        dialog?.dismiss()
        dialog = null
    }

    private fun update() {
        updateSecureFlag()
        if (lock.isCovering()) cover() else uncover()
    }

    /// `FLAG_SECURE` is on all the time App lock is: the recents screen can take its picture before the app hears that
    /// it was left.
    private fun updateSecureFlag() {
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        val wanted = if (lock.isEnabled()) flag else 0
        if (activity.window.attributes.flags and flag == wanted) return
        activity.window.setFlags(wanted, flag)
        // A sheet copies the flag from the window under it when it opens, so the Settings cover in which App lock was
        // just turned on doesn't have it. Android 9 can't list the windows: there that cover gets it when it's reopened.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        for (view in WindowInspector.getGlobalWindowViews()) {
            val params = view.layoutParams as? WindowManager.LayoutParams ?: continue
            if (view === activity.window.decorView || params.flags and flag == wanted) continue
            params.flags = (params.flags and flag.inv()) or wanted
            activity.windowManager.updateViewLayout(view, params)
        }
    }

    private fun cover() {
        contentClock.pause()
        content.visibility = View.INVISIBLE
        if (dialog?.isShowing == true) return
        try {
            dialog = makeDialog().also { it.show() }
        } catch (error: WindowManager.BadTokenException) {
            // The activity is going away. The next start tries again.
            logger.error("App lock's window can't be shown: $error")
            dialog = null
        }
    }

    private fun uncover() {
        content.visibility = View.VISIBLE
        contentClock.resume()
        dialog?.dismiss()
        dialog = null
    }

    private val content: View get() = activity.findViewById(android.R.id.content)

    private fun makeDialog(): ComponentDialog {
        val dialog = ComponentDialog(activity, androidx.appcompat.R.style.Theme_AppCompat_DayNight_NoActionBar)
        dialog.setCancelable(false)
        // Back leaves the app, as on any first screen.
        dialog.onBackPressedDispatcher.addCallback(dialog) { activity.moveTaskToBack(true) }
        val window = checkNotNull(dialog.window) { "A dialog has a window" }
        window.setWindowAnimations(0)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        // The theme's bars are grey and black. Android 15 and later ignore the colors and draw none.
        @Suppress("DEPRECATION")
        window.statusBarColor = Color.TRANSPARENT
        @Suppress("DEPRECATION")
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) window.isNavigationBarContrastEnforced = false
        window.attributes = window.attributes.also {
            it.layoutInDisplayCutoutMode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            } else {
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        val view = ComposeView(dialog.context)
        view.setContent {
            PresentationRootView(ComposeContext()) { context ->
                val isLight = MaterialTheme.colorScheme.background.luminance() >= 0.5f
                SideEffect {
                    val bars = WindowCompat.getInsetsController(window, window.decorView)
                    bars.isAppearanceLightStatusBars = isLight
                    bars.isAppearanceLightNavigationBars = isLight
                }
                KeepLockView().Compose(context = context)
            }
        }
        dialog.setContentView(view)
        window.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        return dialog
    }

    companion object {
        /// The window of the activity in front. A launcher can start a second activity over the first.
        private var current: AppLockWindow? = null
    }
}
