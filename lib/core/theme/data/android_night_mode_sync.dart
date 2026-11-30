import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'android_host.dart';

/// Notifies Android (API 31+) of Fleet's theme so the next native splash can
/// follow Light/Dark/System. Flutter remains the only preference writer.
class AndroidNightModeSync {
  static const channelName = 'com.example.driver_portal_app/theme';
  static const method = 'setNightMode';

  final bool Function() isAndroid;
  final Future<void> Function(String mode) invoke;

  String? _lastSuccessfulMode;

  AndroidNightModeSync({
    bool Function()? isAndroid,
    Future<void> Function(String mode)? invoke,
  }) : isAndroid = isAndroid ?? (() => themeHostIsAndroid),
       invoke = invoke ?? _channelInvoke;

  static Future<void> _channelInvoke(String mode) {
    return const MethodChannel(channelName).invokeMethod<void>(method, mode);
  }

  /// Sends [mode] to native. No-ops off Android. Failures are swallowed.
  Future<void> apply(ThemeMode mode) async {
    if (!isAndroid()) return;
    final value = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
    if (_lastSuccessfulMode == value) return;
    try {
      await invoke(value);
      _lastSuccessfulMode = value;
    } on MissingPluginException {
      // Hot-restart / desktop shells without the channel.
    } on PlatformException {
      // Native rejected or failed; Flutter theme already persisted.
    } catch (_) {}
  }
}
