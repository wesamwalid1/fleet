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
    }
}
