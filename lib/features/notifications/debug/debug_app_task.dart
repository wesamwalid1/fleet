import 'package:flutter/services.dart';

import '../data/notification_host.dart';

/// Moves the current Android task to the background without closing it.
///
/// Other platforms do nothing. A missing channel or activity is ignored.
class DebugAppTask {
  static const channelName = 'com.example.driver_portal_app/debug_task';
  static const method = 'moveTaskToBack';

  final bool Function() isAndroid;
  final Future<void> Function() invoke;

  DebugAppTask({bool Function()? isAndroid, Future<void> Function()? invoke})
    : isAndroid = isAndroid ?? _host,
      invoke = invoke ?? _channel;

  static bool _host() => hostIsAndroid;

  static Future<void> _channel() {
    return const MethodChannel(channelName).invokeMethod<void>(method);
  }

  Future<void> moveToBackground() async {
    if (!isAndroid()) return;
    try {
      await invoke();
    } catch (_) {}
  }
}
