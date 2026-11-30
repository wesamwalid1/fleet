package com.example.driver_portal_app

/**
 * Pure preference/channel parsing for Fleet night mode. No Android framework
 * calls — safe to unit-test on the JVM.
 */
object FleetNightModePrefs {
    const val PREFS_NAME = "FlutterSharedPreferences"
    const val PREFS_KEY = "flutter.app_theme_mode"
    const val CHANNEL = "com.example.driver_portal_app/theme"
    const val METHOD = "setNightMode"

    const val LIGHT = "light"
    const val DARK = "dark"
    const val SYSTEM = "system"

    /** Maps a stored Flutter preference to a channel/native mode string. */
    fun normalizeStoredPreference(raw: String?): String {
        return when (raw) {
            LIGHT, DARK, SYSTEM -> raw
            else -> SYSTEM
        }
    }

    /**
     * Validates a MethodChannel argument. Returns the mode string, or null when
     * the argument is missing or not one of light/dark/system.
     */
    fun validateChannelArgument(raw: Any?): String? {
        return when (raw) {
            LIGHT, DARK, SYSTEM -> raw as String
            else -> null
        }
    }

    /** [UiModeManager.setApplicationNightMode] is API 31+ (Android 12). */
    fun supportsNativeSplashOverride(sdkInt: Int): Boolean = sdkInt >= 31
}
