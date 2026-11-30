package com.example.driver_portal_app

import android.app.UiModeManager
import android.content.Context
import android.os.Build
import android.util.Log

/**
 * Applies Fleet's theme preference to [UiModeManager] on API 31+.
 * Older APIs are a no-op (Phase A covers the first Flutter frame).
 */
object FleetNightModeApplier {
    private const val TAG = "FleetNightMode"

    fun apply(context: Context, preference: String) {
        if (!FleetNightModePrefs.supportsNativeSplashOverride(Build.VERSION.SDK_INT)) {
            return
        }
        try {
            val normalized = FleetNightModePrefs.normalizeStoredPreference(preference)
            val mode =
                when (normalized) {
                    FleetNightModePrefs.DARK -> UiModeManager.MODE_NIGHT_YES
                    FleetNightModePrefs.LIGHT -> UiModeManager.MODE_NIGHT_NO
                    else -> UiModeManager.MODE_NIGHT_AUTO
                }
            val uiModeManager =
                context.getSystemService(UiModeManager::class.java) ?: return
            uiModeManager.setApplicationNightMode(mode)
        } catch (error: Exception) {
            Log.w(TAG, "Failed to apply application night mode", error)
        }
    }

    fun applyFromFlutterPreferences(context: Context) {
        try {
            val prefs =
                context.getSharedPreferences(
                    FleetNightModePrefs.PREFS_NAME,
                    Context.MODE_PRIVATE,
                )
            val raw = prefs.getString(FleetNightModePrefs.PREFS_KEY, null)
            apply(context, FleetNightModePrefs.normalizeStoredPreference(raw))
        } catch (error: Exception) {
            Log.w(TAG, "Failed to read Flutter theme preference", error)
            apply(context, FleetNightModePrefs.SYSTEM)
        }
    }
}
