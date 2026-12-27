package cc.retroshare.retroshare

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import android.util.Log
import kotlin.system.exitProcess

/**
 * The core's process (":retroshare"), seen from the interface's process, and
 * Quit.
 */
object CoreProcess {
    private const val TAG = "CoreProcess"
    private const val QUIT_TIMEOUT_MS = 30_000L
    private const val KILL_TIMEOUT_MS = 3_000L
    private const val INTERFACE_EXIT_DELAY_MS = 1_000L

    /**
     * True from the confirmation of Quit until the app is opened again:
     * nothing may start the core meanwhile. The pages still on screen go on
     * calling it, and a call that finds it down would start it again.
     */
    @Volatile
    var quitting = false

    // Only the processes of this application are listed.
    private fun pids(context: Context): List<Int> {
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        return am.runningAppProcesses.orEmpty()
            .filter { it.processName.endsWith(":retroshare") }
            .map { it.pid }
    }

    private fun waitUntilGone(context: Context, timeoutMs: Long): Boolean {
        val end = SystemClock.elapsedRealtime() + timeoutMs
        while (pids(context).isNotEmpty()) {
            if (SystemClock.elapsedRealtime() >= end) return false
            Thread.sleep(200)
        }
        return true
    }

    /** Ends a core that does not stop or does not answer. Blocks: not on the main thread. */
    fun kill(context: Context): Boolean {
        for (pid in pids(context)) {
            Log.w(TAG, "the core does not stop or does not answer: killing its process $pid")
            Process.killProcess(pid)
        }
        return waitUntilGone(context, KILL_TIMEOUT_MS)
    }

    /**
     * Stops the core, then the app. The core shuts down in its own process
     * after the service has stopped, and closes its links to the friends near
     * the end. Android blocks the network of an app that has nothing on
     * screen, so the activity stays until that process is gone: the friends
     * get the close and see the phone offline at once. A core that is still
     * there after 30 s is killed. Then the app leaves the recent apps list
     * and the interface's process ends too.
     */
    fun quit(activity: Activity) {
        if (quitting) return
        quitting = true
        val app = activity.applicationContext
        RetroShareServiceAndroid.stop(app)
        Thread {
            if (!waitUntilGone(app, QUIT_TIMEOUT_MS)) kill(app)
            activity.runOnUiThread {
                activity.finishAndRemoveTask()
                Handler(Looper.getMainLooper()).postDelayed({
                    // Opened again meanwhile: the new page needs this process.
                    if (quitting) exitProcess(0)
                }, INTERFACE_EXIT_DELAY_MS)
            }
        }.start()
    }
}
