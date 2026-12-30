package cc.retroshare.retroshare

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/**
 * A file or a text sent to this app with the Share button of another one. The
 * other app lends its file only for a moment and the core reads real paths:
 * the file is copied into the app's own folder. The Flutter side takes it from there.
 */
object SharedFiles {
    private const val CHANNEL_NAME = "cc.retroshare.retroshare/shared"
    private const val TAG = "SharedFiles"

    private var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())

    /** What was shared last, kept until the Flutter side takes it. */
    private var pending: Map<String, Any>? = null

    fun registerChannel(engine: FlutterEngine) {
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "takePending") {
                    result.success(pending)
                    pending = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    /** Takes what [intent] shares; [done] is called on the main thread once the other app's file is no longer needed. */
    fun handle(context: Context, intent: Intent?, done: () -> Unit) {
        // Not again when Android restores the app from the recent apps with the intent that started it.
        if (intent == null || intent.action != Intent.ACTION_SEND ||
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        ) {
            done()
            return
        }
        val uri = streamOf(intent)
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)
        if (uri == null) {
            if (!text.isNullOrEmpty()) offer(mapOf("text" to text))
            done()
            return
        }
        // Only what the other app lends: a file:// path could name one of this app's own files.
        if (uri.scheme != "content" || uri.authority?.startsWith(context.packageName) == true) {
            offer(mapOf("error" to "This kind of share is not supported."))
            done()
            return
        }
        val app = context.applicationContext
        thread(name = "shared-file") {
            val got = try {
                copy(app, uri)
            } catch (e: Exception) {
                Log.w(TAG, "shared file not read", e)
                mapOf("error" to (e.message ?: e.javaClass.simpleName))
            }
            main.post {
                offer(got)
                done()
            }
        }
    }

    private fun offer(what: Map<String, Any>) {
        pending = what
        channel?.invokeMethod("shareWaiting", null)
    }

    private fun streamOf(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }

    private fun copy(context: Context, uri: Uri): Map<String, Any> {
        var name: String? = null
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst() && !it.isNull(0)) name = it.getString(0)
        }
        // The name comes from another app: its last part only, never a path.
        val clean = (name ?: uri.lastPathSegment ?: "")
            .substringAfterLast('/').filter { it.code >= 32 }.trim().trimStart('.').ifEmpty { "file" }
        // Not in the cache, which Android empties: friends download the file from here later.
        val folder = File(context.filesDir, "shared/${System.currentTimeMillis()}")
        if (!folder.mkdirs()) throw java.io.IOException("cannot create the folder of the file")
        val file = File(folder, clean)
        try {
            val input = context.contentResolver.openInputStream(uri)
                ?: throw java.io.IOException("the other app does not give the file")
            input.use { from -> file.outputStream().use { from.copyTo(it, 1 shl 16) } }
        } catch (e: Exception) {
            folder.deleteRecursively()
            throw e
        }
        return mapOf("path" to file.path, "name" to clean, "size" to file.length())
    }
}
