package com.dayatlas.app.location

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import com.dayatlas.app.prefs.AppPrefs

/**
 * 200 m circle around the last saved point. Leaving it is the primary wake.
 * The 60 s sample alarm stays armed as the backup when the circle cannot fire.
 */
object WakeRegion {
    const val ACTION = "com.dayatlas.app.WAKE_REGION"
    const val RADIUS_METERS = 200f
    const val RECENTER_METERS = 80.0
    private const val REQ = 2001

    fun shouldRecenter(
        monitoredLat: Double?,
        monitoredLon: Double?,
        nextLat: Double,
        nextLon: Double,
    ): Boolean {
        if (monitoredLat == null || monitoredLon == null) return true
        val distance = com.dayatlas.app.data.Geo.haversineMeters(
            monitoredLat,
            monitoredLon,
            nextLat,
            nextLon,
        )
        return distance >= RECENTER_METERS
    }

    fun arm(context: Context, prefs: AppPrefs = AppPrefs(context)) {
        if (!TrackingController.shouldSample(context, prefs)) return
        if (!PermissionHelper.hasBackgroundLocation(context) &&
            android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.Q
        ) {
            return
        }
        val lat = prefs.lastSampleLat ?: return
        val lon = prefs.lastSampleLon ?: return
        val app = context.applicationContext
        if (!shouldRecenter(prefs.wakeLat, prefs.wakeLon, lat, lon) && prefs.wakeArmed) return
        val manager = app.getSystemService(LocationManager::class.java) ?: return
        runCatching { manager.removeProximityAlert(pending(app)) }
        val armed = runCatching {
            manager.addProximityAlert(lat, lon, RADIUS_METERS, -1L, pending(app))
        }.isSuccess
        prefs.wakeLat = if (armed) lat else null
        prefs.wakeLon = if (armed) lon else null
        prefs.wakeArmed = armed
    }

    fun stop(context: Context, prefs: AppPrefs = AppPrefs(context)) {
        val app = context.applicationContext
        val manager = app.getSystemService(LocationManager::class.java)
        runCatching { manager?.removeProximityAlert(pending(app)) }
        prefs.wakeArmed = false
        prefs.wakeLat = null
        prefs.wakeLon = null
    }

    private fun pending(context: Context): PendingIntent {
        val intent = Intent(context, ProximityReceiver::class.java).setAction(ACTION)
        return PendingIntent.getBroadcast(
            context,
            REQ,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
