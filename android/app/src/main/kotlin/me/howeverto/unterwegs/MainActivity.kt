package me.howeverto.unterwegs

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.KeyEvent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.net.Uri
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

/**
 * Hauptfenster. Zusätzlich ein Kanal „unterwegs/system“ für:
 *  - Prüfungen (GPS, Standortfreigabe, Hintergrund/Akku, Mitteilungen)
 *  - Liste der installierten Apps und Starten von Apps (Moto-Start: Radio, Blitzer …)
 *  - Öffnen der passenden Android-Einstellungen
 */
// AudioServiceFragmentActivity = FlutterFragmentActivity + Radio im Hintergrund (just_audio_background)
class MainActivity : AudioServiceFragmentActivity() {
    // muss vor onStart angelegt werden (ActivityResult für die Strecken-Freigabe)
    private val healthRoutes by lazy { HealthRoutes(this) }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        healthRoutes // anlegen
        super.onCreate(savedInstanceState)
        SharedFiles.handle(this, intent)
    }

    override fun onDestroy() {
        BtHeadset.channel = null
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        SharedFiles.handle(this, intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        healthRoutes.attach(flutterEngine.dartExecutor.binaryMessenger)
        BtHeadset.channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "unterwegs/bt")
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "unterwegs/system")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "checks" -> result.success(SystemChecks.read(this))
                        "takeShared" -> result.success(SharedFiles.take())
                        "btDevices" -> result.success(BtHeadset.bonded(this))
                        "btPermission" -> {
                            if (BtHeadset.hasPermission(this)) {
                                result.success(true)
                            } else {
                                requestPermissions(arrayOf(android.Manifest.permission.BLUETOOTH_CONNECT), 5150)
                                result.success(false)
                            }
                        }
                        // Wurde die App frisch über das Widget geöffnet – oder nur aus „Zuletzt verwendet“
                        // wiederhergestellt? Dann darf der alte Widget-Klick nicht nochmals eine Tour starten.
                        "freshLaunch" -> result.success(
                            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0)
                        "consumeIntent" -> {
                            setIntent(Intent(Intent.ACTION_MAIN))
                            result.success(true)
                        }
                        "apps" -> result.success(listApps())
                        "launch" -> {
                            val ok = launch(call.argument<List<String>>("packages") ?: emptyList())
                            // optional: danach „Play“ senden, damit das Radio gleich spielt
                            val playAfter = call.argument<Int>("playAfterMs") ?: 0
                            if (ok && playAfter > 0) {
                                val h = Handler(Looper.getMainLooper())
                                h.postDelayed({ sendPlay() }, playAfter.toLong())
                                h.postDelayed({ sendPlay() }, playAfter.toLong() + 3000)
                            }
                            result.success(ok)
                        }
                        "mediaPlay" -> {
                            sendPlay()
                            result.success(true)
                        }
                        "openLocationSettings" -> {
                            startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                            result.success(true)
                        }
                        "requestBattery" -> {
                            val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
                            try {
                                startActivity(i)
                            } catch (e: Exception) {
                                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            }
                            result.success(true)
                        }
                        "openNotificationSettings" -> {
                            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                            result.success(true)
                        }
                        "openAppSettings" -> {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("system", e.message, null)
                }
            }
    }

    private fun listApps(): List<Map<String, Any>> {
        val pm = packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(intent, 0)
            .filter { it.activityInfo.packageName != packageName }
            .map {
                val icon = try {
                    val d = it.loadIcon(pm)
                    val size = 96
                    val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                    val c = Canvas(bmp)
                    d.setBounds(0, 0, size, size)
                    d.draw(c)
                    val out = ByteArrayOutputStream()
                    bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
                    out.toByteArray()
                } catch (e: Exception) {
                    ByteArray(0)
                }
                mapOf(
                    "package" to it.activityInfo.packageName,
                    "label" to it.loadLabel(pm).toString(),
                    "icon" to icon
                )
            }
            .distinctBy { it["package"] }
            .sortedBy { (it["label"] as String).lowercase() }
    }

    /**
     * Sendet die Medientaste „Play“ – wie die Play-Taste am Kopfhörer oder Lenker.
     * Android leitet sie an die zuletzt aktive Musik-/Radio-App weiter.
     * „Play“ (nicht „Play/Pause“): läuft die Musik schon, passiert nichts.
     */
    private fun sendPlay() {
        val am = applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val t = SystemClock.uptimeMillis()
        am.dispatchMediaKeyEvent(KeyEvent(t, t, KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PLAY, 0))
        am.dispatchMediaKeyEvent(KeyEvent(t, t, KeyEvent.ACTION_UP, KeyEvent.KEYCODE_MEDIA_PLAY, 0))
    }

    /** Startet mehrere Apps auf einmal – die letzte liegt danach oben. */
    private fun launch(packages: List<String>): Boolean {
        val intents = packages.mapNotNull { p ->
            packageManager.getLaunchIntentForPackage(p)?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        if (intents.isEmpty()) return false
        startActivities(intents.toTypedArray())
        return true
    }
}
