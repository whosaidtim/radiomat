package de.whosaidtim.radiomat

import android.util.Log
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.app.FlutterApplication

/**
 * Wärmt beim Prozessstart die geteilte Flutter-Engine von audio_service vor.
 *
 * Android Auto startet den Prozess nur über den MediaBrowser-Dienst –
 * ohne Activity. Der Engine-Start (Dart-Isolate + AudioService.init)
 * läuft dann bereits, bevor Android Auto auf den Browse-Root zugreift.
 * Ohne das Vorwärmen muss erst die Activity geöffnet werden, damit der
 * Dienst in Android Auto wieder sichtbar wird.
 */
class RadiomatApplication : FlutterApplication() {
    override fun onCreate() {
        super.onCreate()
        try {
            AudioServicePlugin.getFlutterEngine(this)
        } catch (e: Exception) {
            Log.w("RadiomatApplication", "Audio-Engine konnte nicht vorgewärmt werden", e)
        }
    }
}
