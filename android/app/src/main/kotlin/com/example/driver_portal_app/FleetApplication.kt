package com.example.driver_portal_app

import android.app.Application

/**
 * Applies the saved Fleet theme to [android.app.UiModeManager] early so Android
 * 12+ splash resources can follow Light/Dark/System on the next cold start.
 */
class FleetApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        FleetNightModeApplier.applyFromFlutterPreferences(this)
    }
}
