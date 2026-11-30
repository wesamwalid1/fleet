package com.example.driver_portal_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.driver_portal_app/debug_task",
        ).setMethodCallHandler { call, result ->
            if (call.method == "moveTaskToBack") {
                // Leaves the task alive. true also backgrounds a non-root activity.
                result.success(moveTaskToBack(true))
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FleetNightModePrefs.CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method != FleetNightModePrefs.METHOD) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val mode = FleetNightModePrefs.validateChannelArgument(call.arguments)
            if (mode == null) {
                result.error(
                    "invalid_args",
                    "setNightMode expects light, dark, or system",
                    null,
                )
                return@setMethodCallHandler
            }
            FleetNightModeApplier.apply(applicationContext, mode)
            result.success(null)
        }
    }
}
