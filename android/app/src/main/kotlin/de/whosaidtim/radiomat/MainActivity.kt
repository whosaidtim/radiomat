package de.whosaidtim.radiomat

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Die Activity erbt von AudioServiceActivity, damit audio_service die
 * MediaSession binden und System-Medientasten sowie Android Auto korrekt
 * verarbeiten kann.
 *
 * Zusätzlich nimmt sie VIEW-Intents für .radiomat-Dateien entgegen
 * (Dateimanager/Downloads → „Öffnen mit Radiomat“) und übergibt die
 * lokale Datei an Dart, damit der Import-Dialog erscheinen kann.
 * content://-URIs werden dafür in den Cache kopiert, weil Dart keine
 * SAF-URIs lesen kann.
 */
class MainActivity : AudioServiceActivity() {
    private var pendingUri: Uri? = null
    private var channel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureIntent(intent, notify = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL,
        )
        channel?.setMethodCallHandler { call, result ->
            if (call.method == "getInitialFilePath") {
                val uri = pendingUri
                pendingUri = null
                result.success(uri?.let { resolveToFilePath(it) })
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureIntent(intent, notify = true)
    }

    /** Deeplink-Routing der Flutter-Activity abschalten: Der VIEW-Pfad
     *  (Dateipfad) darf nicht als Route interpretiert werden. */
    override fun shouldHandleDeeplinking(): Boolean = false

    private fun captureIntent(intent: Intent?, notify: Boolean) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        pendingUri = uri
        if (!notify) return
        val path = resolveToFilePath(uri)
        if (path != null) {
            channel?.invokeMethod("onOpenBackup", path)
        }
    }

    private fun resolveToFilePath(uri: Uri): String? {
        if (uri.scheme == "file") return uri.path
        if (uri.scheme != "content") return null
        return try {
            val dir = File(cacheDir, "incoming").apply { mkdirs() }
            val out = File(dir, "backup_${System.currentTimeMillis()}.radiomat")
            val input = contentResolver.openInputStream(uri) ?: return null
            input.use { stream ->
                out.outputStream().use { stream.copyTo(it) }
            }
            if (out.exists() && out.length() > 0) out.absolutePath else null
        } catch (e: Exception) {
            Log.w(TAG, "Backup-Datei konnte nicht gelesen werden", e)
            null
        }
    }

    private companion object {
        const val TAG = "RadiomatMainActivity"
        const val CHANNEL = "de.whosaidtim.radiomat/backup_intent"
    }
}
