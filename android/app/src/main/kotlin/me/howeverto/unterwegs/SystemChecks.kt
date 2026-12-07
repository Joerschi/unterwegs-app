package me.howeverto.unterwegs

import android.Manifest
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.location.LocationManager
import android.os.PowerManager

/** Prüft, ob alles für eine zuverlässige Aufzeichnung bereit ist. */
object SystemChecks {
    fun read(ctx: Context): Map<String, Boolean> {
        val lm = ctx.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val gps = try { lm.isProviderEnabled(LocationManager.GPS_PROVIDER) } catch (e: Exception) { false }
        val permission = ctx.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val battery = pm.isIgnoringBatteryOptimizations(ctx.packageName)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notifications = nm.areNotificationsEnabled()
        return mapOf(
            "gps" to gps,
            "permission" to permission,
            "battery" to battery,
            "notifications" to notifications
        )
    }
}
