package me.howeverto.unterwegs

import androidx.activity.result.ActivityResultLauncher
import androidx.fragment.app.FragmentActivity
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.contracts.ExerciseRouteRequestContract
import androidx.health.connect.client.records.ExerciseRoute
import androidx.health.connect.client.records.ExerciseRouteResult
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.lifecycle.lifecycleScope
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.launch
import java.time.Instant

/**
 * Liest die GPS-Strecke eines Samsung-Health-Trainings aus Health Connect.
 * Kanal „unterwegs/health“, Methode „route“ (start, end in ms).
 * Antwort: Liste von {lat, lon, ele, t} – leer, wenn das Training keine Strecke hat;
 * null, wenn die Freigabe abgelehnt wurde.
 * Android fragt beim ersten Mal pro Training: „Strecke für Unterwegs freigeben?“
 */
class HealthRoutes(private val activity: FragmentActivity) {
    private var pending: MethodChannel.Result? = null
    private val launcher: ActivityResultLauncher<String> =
        activity.registerForActivityResult(ExerciseRouteRequestContract()) { route: ExerciseRoute? ->
            val r = pending
            pending = null
            r?.success(route?.let { toList(it) })
        }

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, "unterwegs/health").setMethodCallHandler { call, result ->
            if (call.method != "route") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val start = (call.argument<Number>("start") ?: 0).toLong()
            val end = (call.argument<Number>("end") ?: 0).toLong()
            activity.lifecycleScope.launch {
                try {
                    read(start, end, result)
                } catch (e: Exception) {
                    result.error("route", e.message ?: e.toString(), null)
                }
            }
        }
    }

    private suspend fun read(start: Long, end: Long, result: MethodChannel.Result) {
        if (HealthConnectClient.getSdkStatus(activity) != HealthConnectClient.SDK_AVAILABLE) {
            result.error("route", "Health Connect nicht verfügbar", null)
            return
        }
        val client = HealthConnectClient.getOrCreate(activity)
        val res = client.readRecords(
            ReadRecordsRequest(
                ExerciseSessionRecord::class,
                TimeRangeFilter.between(Instant.ofEpochMilli(start - 120_000), Instant.ofEpochMilli(end + 120_000))
            )
        )
        // Training mit der grössten Überschneidung
        val s = res.records.maxByOrNull { r ->
            val a = maxOf(r.startTime.toEpochMilli(), start)
            val b = minOf(r.endTime.toEpochMilli(), end)
            b - a
        }
        if (s == null) {
            result.success(emptyList<Map<String, Any>>())
            return
        }
        when (val rr = s.exerciseRouteResult) {
            is ExerciseRouteResult.Data -> result.success(toList(rr.exerciseRoute))
            is ExerciseRouteResult.ConsentRequired -> {
                pending?.success(null)
                pending = result
                launcher.launch(s.metadata.id)
            }
            else -> result.success(emptyList<Map<String, Any>>())
        }
    }

    private fun toList(route: ExerciseRoute): List<Map<String, Any>> = route.route.map { l ->
        mapOf(
            "lat" to l.latitude,
            "lon" to l.longitude,
            "ele" to (l.altitude?.inMeters ?: 0.0),
            "t" to l.time.toEpochMilli(),
        )
    }
}
