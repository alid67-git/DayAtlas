package com.dayatlas.app.location

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import com.dayatlas.app.prefs.AppPrefs

/** Leaving the 200 m circle takes one short GPS sample. The 60 s alarm stays armed. */
class ProximityReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val entering = intent?.getBooleanExtra(LocationManager.KEY_PROXIMITY_ENTERING, true) ?: return
        if (entering) return
        val prefs = AppPrefs(context)
        if (prefs.dailyMode) prefs.trackingEnabled = true
        if (!TrackingController.shouldSample(context, prefs)) return
        SampleStarter.armThenStart(context, prefs)
    }
}
