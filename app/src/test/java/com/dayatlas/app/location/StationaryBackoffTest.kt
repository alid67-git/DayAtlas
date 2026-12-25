package com.dayatlas.app.location

import com.dayatlas.app.prefs.AppPrefs
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class StationaryBackoffTest {
    private val allowed = AppPrefs.ALLOWED_INTERVAL_SECONDS

    @Test
    fun intervalStaysSixtyWhileStillOrMoving() {
        var state = StationaryBackoff.reset(30)
        state = StationaryBackoff.onSample(41.0, 29.0, 30, state, allowed)
        assertEquals(60, state.effectiveIntervalSeconds)
        state = StationaryBackoff.onSample(41.01, 29.0, 30, state, allowed)
        assertEquals(60, state.effectiveIntervalSeconds)
        repeat(6) {
            state = StationaryBackoff.onSample(41.01, 29.0, 30, state, allowed)
            assertEquals(60, state.effectiveIntervalSeconds)
        }
    }

    @Test
    fun gpsDoesNotStayWarmBetweenFixedSamples() {
        assertFalse(StationaryBackoff.keepsGpsWarm(60))
    }
}
