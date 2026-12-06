package me.howeverto.unterwegs

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Startbildschirm-Widget: Tour mit einem Tipp starten bzw. laufende Tour öffnen. */
class TourWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        val recording = widgetData.getBoolean("recording", false)
        val status = widgetData.getString("status", null) ?: "Bereit für die nächste Tour"
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.tour_widget)
            views.setTextViewText(R.id.widget_status, status)
            views.setTextViewText(R.id.widget_button, if (recording) "ÖFFNEN" else "▶ START")
            val uri = Uri.parse(if (recording) "unterwegs://open" else "unterwegs://start")
            val intent = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, uri)
            views.setOnClickPendingIntent(R.id.widget_root, intent)
            views.setOnClickPendingIntent(R.id.widget_button, intent)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
