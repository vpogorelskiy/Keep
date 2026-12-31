package keep.module

import android.app.job.JobScheduler
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.os.Bundle
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.analytics.FirebaseAnalytics
import com.google.firebase.crashlytics.CustomKeysAndValues
import com.google.firebase.crashlytics.FirebaseCrashlytics
import java.io.File
import java.io.IOException

/// The calls into Firebase. When to make them is decided in Swift, by `AndroidAnalyticsService` (ADR 0093).
///
/// The manifest removes the content provider that starts Firebase by itself, so nothing runs before `start`.
internal object FirebaseReporting {
    /// The config is in string resources, which `Android/app/build.gradle.kts` makes from google-services.json.
    fun hasConfiguration(context: Context): Boolean = FirebaseOptions.fromResource(context) != null

    fun start(context: Context) {
        val options = checkNotNull(FirebaseOptions.fromResource(context)) { "This build has no Firebase config" }
        CrashMessageFilter.install {
            FirebaseApp.initializeApp(context, options)
        }
    }

    fun setCollectionEnabled(context: Context, enabled: Boolean) {
        CrashMessageFilter.isReporting = enabled
        runEach(
            { FirebaseAnalytics.getInstance(context).setAnalyticsCollectionEnabled(enabled) },
            { FirebaseCrashlytics.getInstance().setCrashlyticsCollectionEnabled(enabled) }
        )
    }

    /// `deleteUnsentReports` covers only what earlier launches left. Errors of this launch lie in files that Crashlytics
    /// would send after the next start, and reports it already handed over wait in the queue of Google's transport library.
    fun discardUnsentData(context: Context) = runEach(
        { FirebaseAnalytics.getInstance(context).resetAnalyticsData() },
        { FirebaseCrashlytics.getInstance().deleteUnsentReports() },
        { cancelUploads(context) },
        { deleteErrorFiles(context) },
        { emptyUploadQueue(context) }
    )

    /// Everything Firebase keeps on the device, its installation ID included. Only while Firebase isn't started.
    fun deleteStoredData(context: Context) = runEach({ cancelUploads(context) }, { deleteFiles(context) })

    private fun deleteFiles(context: Context) {
        val settings = File(context.filesDir, "datastore")
        val files = context.filesDir.children { it in FILES || it.startsWith("PersistedInstallation") } +
            settings.children { it.startsWith("firebase", ignoreCase = true) }
        val preferences = File(context.dataDir, "shared_prefs").children { name -> PREFERENCES.any { name.startsWith(it) } }
        val databases = context.databaseList().filter { it in DATABASES }
        val failed = files.filterNot { it.deleteRecursively() }.map { it.name } +
            preferences.map { it.nameWithoutExtension }.filterNot { context.deleteSharedPreferences(it) } +
            databases.filterNot { context.deleteDatabase(it) }
        if (failed.isNotEmpty()) throw IOException("couldn't be deleted: $failed")
    }

    /// `parameters` holds texts only; Skip's bridge loses the map's types.
    fun logEvent(context: Context, name: String, parameters: Map<*, *>) {
        val bundle = Bundle()
        parameters.forEach { (key, value) -> bundle.putString("$key", "$value") }
        FirebaseAnalytics.getInstance(context).logEvent(name, bundle)
    }

    fun recordError(domain: String, code: Long, metadata: Map<*, *>) {
        val keys = CustomKeysAndValues.Builder()
        metadata.forEach { (key, value) -> keys.putString("$key", "$value") }
        FirebaseCrashlytics.getInstance().recordException(ReportedError(domain, code), keys.build())
    }

    /// Runs every step, also after one failed, so that a locked database doesn't keep files from being deleted.
    private fun runEach(vararg steps: () -> Unit) {
        val failures = steps.mapNotNull { runCatching(it).exceptionOrNull() }
        val first = failures.firstOrNull() ?: return
        failures.drop(1).forEach(first::addSuppressed)
        throw first
    }

    /// The open session's own file stays: Crashlytics goes on using it if sharing is turned on again.
    private fun deleteErrorFiles(context: Context) {
        val left = File(context.filesDir, CRASHLYTICS_FOLDER).walkBottomUp()
            .filter { it.isFile && (it.name.startsWith("event") || it.parentFile?.name?.endsWith("reports") == true) }
            .filterNot { it.delete() }
            .count()
        if (left > 0) throw IOException("$left crash report files couldn't be deleted")
    }

    private fun emptyUploadQueue(context: Context) {
        val queue = context.getDatabasePath(TRANSPORT_DATABASE)
        if (!queue.exists()) return
        SQLiteDatabase.openDatabase(queue.path, null, SQLiteDatabase.OPEN_READWRITE).use { database ->
            database.setForeignKeyConstraintsEnabled(true)
            database.delete("events", null, null)
        }
    }

    private fun cancelUploads(context: Context) {
        val scheduler = context.getSystemService(JobScheduler::class.java) ?: return
        scheduler.allPendingJobs.filter { it.service.className in UPLOAD_SERVICES }.forEach { scheduler.cancel(it.id) }
    }

    private fun File.children(matching: (String) -> Boolean): List<File> = listFiles().orEmpty().filter { matching(it.name) }

    private const val CRASHLYTICS_FOLDER = ".crashlytics.v3"
    private const val TRANSPORT_DATABASE = "com.google.android.datatransport.events"
    /// Analytics keeps its settings in `phenotype`.
    private val FILES = setOf(CRASHLYTICS_FOLDER, "generatefid.lock", "phenotype")
    private val PREFERENCES = listOf("com.google.firebase.", "com.google.android.gms.measurement.")
    private val DATABASES = setOf(TRANSPORT_DATABASE, "google_app_measurement.db", "google_app_measurement_local.db")
    private val UPLOAD_SERVICES = setOf(
        "com.google.android.datatransport.runtime.scheduling.jobscheduling.JobInfoSchedulerService",
        "com.google.android.gms.measurement.AppMeasurementJobService"
    )
}

/// An error Swift reported. Crashlytics groups reports by their stack trace, which would be the same bridge code for all
/// of them, so the trace names the error instead: one issue per domain and code, as on iOS.
private class ReportedError(domain: String, code: Long) : Exception("$domain $code") {
    init {
        stackTrace = arrayOf(StackTraceElement(domain, "code$code", null, -1))
    }
}

/// Crashlytics sends the message of the exception that ended the app, and a message can quote the user's data, such as
/// the name of the space file. It gets a copy without messages; Android's own handler gets the original.
private object CrashMessageFilter {
    /// Set by Swift's `AndroidAnalyticsService`, together with the SDK's own switches.
    @Volatile
    var isReporting = false

    /// `startCrashlytics` puts Crashlytics' handler between the two set here.
    fun install(startCrashlytics: () -> Unit) {
        val system = Thread.getDefaultUncaughtExceptionHandler()
        var original: Throwable? = null
        Thread.setDefaultUncaughtExceptionHandler { thread, error -> system?.uncaughtException(thread, original ?: error) }
        try {
            startCrashlytics()
        } catch (error: Throwable) {
            Thread.setDefaultUncaughtExceptionHandler(system)
            throw error
        }
        val crashlytics = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            if (isReporting) {
                original = error
                crashlytics?.uncaughtException(thread, CrashWithoutMessage.of(error))
            } else {
                system?.uncaughtException(thread, error)
            }
        }
    }
}

/// The type and the stack trace of an exception, and of what caused it.
private class CrashWithoutMessage private constructor(type: String, cause: Throwable?) : Throwable(type, cause) {
    companion object {
        /// A chain of causes can be a circle.
        private const val MAX_CAUSES = 8

        fun of(error: Throwable, depth: Int = 0): Throwable {
            val cause = error.cause?.takeIf { depth < MAX_CAUSES }?.let { of(it, depth + 1) }
            return CrashWithoutMessage(error.javaClass.name, cause).also { it.stackTrace = error.stackTrace }
        }
    }
}
