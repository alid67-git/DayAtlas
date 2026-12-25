package com.dayatlas.app.location

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WakeRegionTest {
    @Test
    fun recentersOnlyAfterAboutEightyMeters() {
        assertTrue(WakeRegion.shouldRecenter(null, null, 41.0, 29.0))
        assertFalse(WakeRegion.shouldRecenter(41.0, 29.0, 41.0002, 29.0))
        assertTrue(WakeRegion.shouldRecenter(41.0, 29.0, 41.002, 29.0))
    }
}
