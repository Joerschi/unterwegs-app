package me.howeverto.unterwegs

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Startbildschirm-Widget:
 *  Zeile 1: Status + START (Tour aufzeichnen) bzw. ÖFFNEN (laufende Tour)
 *  Zeile 2: Prüfungen (GPS, Hintergrund) + MOTO (Tour + Radio/Blitzer-Apps starten)
 */
class TourWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val recording = widgetData.getBoolean("recording", false)
        val status = widgetData.getString("status", null) ?: "Bereit für die nächste Tour"
        val motoApps = widgetData.getString("motoApps", null) ?: ""

        val c = SystemChecks.read(context)
        val gpsOk = c["gps"] == true && c["permission"] == true
        val bgOk = c["battery"] == true && c["notifications"] == true
        val checks = (if (gpsOk) "📍 GPS ✓" else "📍 GPS ✗") + "   " + (if (bgOk) "🔋 Hintergrund ✓" else "🔋 Hintergrund ⚠")
        val allOk = gpsOk && bgOk

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.tour_widget)
            views.setTextViewText(R.id.widget_status, status)
            views.setTextViewText(R.id.widget_button, if (recording) "ÖFFNEN" else "▶ START")
            views.setTextViewText(R.id.widget_checks, checks)
            views.setTextColor(R.id.widget_checks, if (allOk) Color.parseColor("#7EC636") else Color.parseColor("#FFB020"))
            views.setTextViewText(R.id.widget_moto, if (motoApps.isEmpty()) "🏍 MOTO" else "🏍 MOTO + APPS")

            val main = HomeWidgetLaunchIntent.getActivity(
                context, MainActivity::class.java, Uri.parse(if (recording) "unterwegs://open" else "unterwegs://start"))
            val moto = HomeWidgetLaunchIntent.getActivity(
                context, MainActivity::class.java, Uri.parse(if (recording) "unterwegs://open" else "unterwegs://moto"))
            val check = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("unterwegs://check"))

            views.setOnClickPendingIntent(R.id.widget_row_main, main)
            views.setOnClickPendingIntent(R.id.widget_button, main)
            views.setOnClickPendingIntent(R.id.widget_moto, moto)
            views.setOnClickPendingIntent(R.id.widget_checks, check)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
