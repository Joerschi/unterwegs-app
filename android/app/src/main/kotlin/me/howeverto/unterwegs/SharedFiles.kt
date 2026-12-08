package me.howeverto.unterwegs

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File

/**
 * Empfängt Dateien über „Teilen → Unterwegs“ (z. B. GPX aus Samsung Health)
 * und legt sie im Cache ab. Flutter holt sie mit „takeShared“ ab.
 */
object SharedFiles {
    private val pending = mutableListOf<String>()

    fun handle(activity: Activity, intent: Intent?) {
        if (intent == null) return
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return
        val uris = mutableListOf<Uri>()
        when (intent.action) {
            Intent.ACTION_SEND -> {
                @Suppress("DEPRECATION")
                (intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))?.let { uris.add(it) }
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)?.let { uris.addAll(it) }
            }
            Intent.ACTION_VIEW -> intent.data?.let { if (it.scheme == "content" || it.scheme == "file") uris.add(it) }
            else -> return
        }
        if (uris.isEmpty()) return
        val dir = File(activity.cacheDir, "shared").apply { mkdirs() }
        for ((i, u) in uris.withIndex()) {
            try {
                var name = "geteilt_${System.currentTimeMillis()}_$i.gpx"
                activity.contentResolver.query(u, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                    if (c.moveToFirst()) c.getString(0)?.let { n -> name = n.replace(Regex("[^\\w.\\- ]"), "_") }
                }
                val f = File(dir, name)
                activity.contentResolver.openInputStream(u)?.use { inp -> f.outputStream().use { inp.copyTo(it) } }
                pending.add(f.absolutePath)
            } catch (_: Exception) {
            }
        }
        // nicht nochmals verarbeiten (Drehen, Zurückkehren)
        activity.intent = Intent(Intent.ACTION_MAIN)
    }

    fun take(): List<String> {
        val out = pending.toList()
        pending.clear()
        return out
    }
}
