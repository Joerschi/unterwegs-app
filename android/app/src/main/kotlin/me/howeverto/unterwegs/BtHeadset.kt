package me.howeverto.unterwegs

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import io.flutter.plugin.common.MethodChannel

/**
 * Bluetooth-Headset (z. B. im Helm) verbunden → Radio bzw. Moto-Tour starten.
 * Läuft die App gerade, passiert es sofort; sonst erscheint eine Benachrichtigung
 * mit „Radio“ / „Moto-Tour“ (Android erlaubt einen Start aus dem Hintergrund nur so).
 */
object BtHeadset {
    /** gesetzt, solange die Flutter-Oberfläche läuft */
    var channel: MethodChannel? = null
    private const val CH_ID = "unterwegs_headset"
    private const val NOTE_ID = 5151

    private fun prefs(c: Context) = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
    fun device(c: Context): String? = prefs(c).getString("flutter.btDevice", null)
    fun action(c: Context): String = prefs(c).getString("flutter.btAction", "radio") ?: "radio"

    fun hasPermission(c: Context) = Build.VERSION.SDK_INT < 31 ||
        ContextCompat.checkSelfPermission(c, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED

    @SuppressLint("MissingPermission")
    fun bonded(c: Context): List<Map<String, String>> {
        if (!hasPermission(c)) return emptyList()
        val bt = (c.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager).adapter ?: return emptyList()
        return bt.bondedDevices.map { mapOf("address" to it.address, "name" to (it.name ?: it.address)) }
            .sortedBy { it["name"] }
    }

    @SuppressLint("MissingPermission")
    fun onConnected(c: Context, dev: BluetoothDevice) {
        val want = device(c) ?: return
        if (dev.address != want) return
        val act = action(c)
        if (act == "off") return
        val ch = channel
        if (ch != null) {
            ch.invokeMethod("connected", act)
            return
        }
        notify(c, if (hasPermission(c)) dev.name ?: "Headset" else "Headset")
    }

    fun onDisconnected(dev: BluetoothDevice, c: Context) {
        if (dev.address != device(c)) return
        channel?.invokeMethod("disconnected", null)
        (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(NOTE_ID)
    }

    private fun notify(c: Context, name: String) {
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CH_ID) == null) {
            nm.createNotificationChannel(
                NotificationChannel(CH_ID, "Headset", NotificationManager.IMPORTANCE_HIGH)
                    .apply { description = "Radio/Tour starten, wenn das Headset verbunden wird" })
        }
        val radio = HomeWidgetLaunchIntent.getActivity(c, MainActivity::class.java, Uri.parse("unterwegs://radio"))
        val moto = HomeWidgetLaunchIntent.getActivity(c, MainActivity::class.java, Uri.parse("unterwegs://moto"))
        val main = if (action(c) == "moto") moto else radio
        val n = NotificationCompat.Builder(c, CH_ID)
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle("$name verbunden")
            .setContentText(if (action(c) == "moto") "Antippen: Motorrad-Tour mit Radio starten" else "Antippen: Radio starten")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_RECOMMENDATION)
            .setAutoCancel(true)
            .setTimeoutAfter(10 * 60 * 1000L)
            .setContentIntent(main)
            .addAction(0, "▶ Radio", radio)
            .addAction(0, "🏍 Moto-Tour", moto)
            .build()
        try {
            nm.notify(NOTE_ID, n)
        } catch (_: SecurityException) {
        }
    }
}

class BtReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        @Suppress("DEPRECATION")
        val dev: BluetoothDevice = (if (Build.VERSION.SDK_INT >= 33)
            intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
        else intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)) ?: return
        when (intent.action) {
            BluetoothDevice.ACTION_ACL_CONNECTED -> BtHeadset.onConnected(context, dev)
            BluetoothDevice.ACTION_ACL_DISCONNECTED -> BtHeadset.onDisconnected(dev, context)
        }
    }
}
