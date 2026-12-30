package cc.retroshare.retroshare

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * What another app sends: a file or a text (Share), a retroshare:// link.
 * Android opens the activity that takes them inside the other app: MainActivity
 * there would be a second interface next to the one already open. This one
 * shows nothing, takes what is sent and brings the app itself to the front.
 */
class IncomingActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Restored by Android: what was sent has been taken already.
        if (savedInstanceState != null) {
            finish()
            return
        }
        ExternalLinks.handle(intent)
        // The other app lends its file as long as this activity lives: it
        // ends once the file is copied.
        SharedFiles.handle(this, intent) { finish() }
        // As the icon does: the open app comes back as it is, or starts.
        startActivity(
            Intent(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .setClass(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED),
        )
    }
}
