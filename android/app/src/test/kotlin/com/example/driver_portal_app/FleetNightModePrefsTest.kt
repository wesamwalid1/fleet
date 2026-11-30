package com.example.driver_portal_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class FleetNightModePrefsTest {
    @Test
    fun normalizeStoredPreference_acceptsLightDarkSystem() {
        assertEquals("light", FleetNightModePrefs.normalizeStoredPreference("light"))
        assertEquals("dark", FleetNightModePrefs.normalizeStoredPreference("dark"))
        assertEquals("system", FleetNightModePrefs.normalizeStoredPreference("system"))
    }

    @Test
    fun normalizeStoredPreference_missingOrInvalidFallsBackToSystem() {
        assertEquals("system", FleetNightModePrefs.normalizeStoredPreference(null))
        assertEquals("system", FleetNightModePrefs.normalizeStoredPreference(""))
        assertEquals("system", FleetNightModePrefs.normalizeStoredPreference("nope"))
        assertEquals("system", FleetNightModePrefs.normalizeStoredPreference("LIGHT"))
    }

    @Test
    fun validateChannelArgument_acceptsOnlyExactModes() {
        assertEquals("light", FleetNightModePrefs.validateChannelArgument("light"))
        assertEquals("dark", FleetNightModePrefs.validateChannelArgument("dark"))
        assertEquals("system", FleetNightModePrefs.validateChannelArgument("system"))
    }

    @Test
    fun validateChannelArgument_rejectsInvalidArgs() {
        assertNull(FleetNightModePrefs.validateChannelArgument(null))
        assertNull(FleetNightModePrefs.validateChannelArgument(1))
        assertNull(FleetNightModePrefs.validateChannelArgument("Light"))
        assertNull(FleetNightModePrefs.validateChannelArgument(""))
        assertNull(FleetNightModePrefs.validateChannelArgument(listOf("dark")))
    }

    @Test
    fun supportsNativeSplashOverride_onlyFromApi31() {
        assertEquals(false, FleetNightModePrefs.supportsNativeSplashOverride(24))
        assertEquals(false, FleetNightModePrefs.supportsNativeSplashOverride(30))
        assertEquals(true, FleetNightModePrefs.supportsNativeSplashOverride(31))
        assertEquals(true, FleetNightModePrefs.supportsNativeSplashOverride(36))
    }
}
