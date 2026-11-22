import 'package:flutter/foundation.dart';

import '../domain/entities/app_notification.dart';
import '../domain/local_notification_publisher.dart';
import 'android_notification_id.dart';
import 'android_sdk_int.dart';

/// Android tray operations used by [AndroidLocalNotificationPublisher].
///
/// The plugin implementation lives behind this boundary so tests can record
/// calls without starting Android.
abstract class AndroidNotificationClient {
  Future<void> initialize({required String icon});

  Future<void> createChannel({
    required String id,
    required String name,
    required String importance,
  });

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
    required String channelId,
    required String channelName,
    required String icon,
    required String importance,
    required String priority,
  });

  Future<void> cancel({required int id});

  Future<void> cancelAll();

  /// Android 13+ runtime notification permission.
  ///
  /// True when granted, false when denied, null when the platform did not
  /// report a result.
  Future<bool?> requestNotificationsPermission();

  /// Whether notifications may be posted on Android 12 and older.
  ///
  /// True when enabled, false when disabled, null when the platform did not
  /// report a result.
  Future<bool?> areNotificationsEnabled();
}

/// Android implementation of [LocalNotificationPublisher].
///
/// [AppNotification] stores structured fields, not display text, so [titleOf]
/// and [bodyOf] supply the shade copy. The string [AppNotification.id] is
/// kept as the payload. The tray id is [androidNotificationId] of that string,
/// so [replace] updates the same shade entry.
///
/// [initialize] does not ask for permission. Call [requestPermission] for that.
class AndroidLocalNotificationPublisher implements LocalNotificationPublisher {
  static const channelId = 'fleet_outcomes';
  static const iconName = 'ic_notification';
  static const high = 'high';

  /// First Android release that requires the notification runtime permission.
  static const postNotificationsApi = 33;

  final AndroidNotificationClient _client;
  final String Function(AppNotification notification) _titleOf;
  final String Function(AppNotification notification) _bodyOf;
  final String _channelName;
  final bool Function() _isAndroid;
  final int Function() _androidSdkInt;

  Future<void>? _ready;

  AndroidLocalNotificationPublisher({
    required this._client,
    required this._titleOf,
    required this._bodyOf,
    this._channelName = 'Fleet',
    bool Function()? isAndroid,
    int Function()? androidSdkInt,
  }) : _isAndroid = isAndroid ?? _hostIsAndroid,
       _androidSdkInt = androidSdkInt ?? readAndroidSdkInt;

  /// Prepares the plugin and creates [channelId] once.
  ///
  /// A no-op off Android. Concurrent callers share the in-flight attempt.
  /// A failed attempt is forgotten so a later call can try again. A successful
  /// attempt is kept. This does not schedule another attempt by itself.
  Future<void> initialize() {
    if (!_isAndroid()) return Future<void>.value();
    final existing = _ready;
    if (existing != null) return existing;
    final attempt = _start();
    _ready = attempt;
    return attempt;
  }

  Future<void> _start() async {
    // Yield first so [_ready] is stored before a failure can clear it.
    await Future<void>.value();
    try {
      await _client.initialize(icon: iconName);
      await _client.createChannel(
        id: channelId,
        name: _channelName,
        importance: high,
      );
    } catch (_) {
      _ready = null;
      rethrow;
    }
  }

  @override
  Future<void> show(AppNotification notification) => _post(notification);

  @override
  Future<void> replace(AppNotification notification) => _post(notification);

  Future<void> _post(AppNotification notification) async {
    if (!_isAndroid()) return;
    await initialize();
    await _client.show(
      id: androidNotificationId(notification.id),
      title: _titleOf(notification),
      body: _bodyOf(notification),
      payload: notification.id,
      channelId: channelId,
      channelName: _channelName,
      icon: iconName,
      importance: high,
      priority: high,
    );
  }

  @override
  Future<void> cancel(String notificationId) async {
    if (!_isAndroid()) return;
    await initialize();
    await _client.cancel(id: androidNotificationId(notificationId));
  }

  @override
  Future<void> cancelAll() async {
    if (!_isAndroid()) return;
    await initialize();
    await _client.cancelAll();
  }

  @override
  Future<LocalNotificationPermission> permissionStatus() async {
    if (!_isAndroid()) return LocalNotificationPermission.granted;
    final allowed = await _client.areNotificationsEnabled();
    if (allowed == null) {
      throw StateError('notification permission status is unavailable');
    }
    if (allowed) return LocalNotificationPermission.granted;
    return LocalNotificationPermission.denied;
  }

  @override
  Future<LocalNotificationPermission> requestPermission() async {
    if (!_isAndroid()) return LocalNotificationPermission.granted;
    await initialize();
    final allowed = _androidSdkInt() >= postNotificationsApi
        ? await _client.requestNotificationsPermission()
        : await _client.areNotificationsEnabled();
    if (allowed == true) return LocalNotificationPermission.granted;
    return LocalNotificationPermission.denied;
  }
}

bool _hostIsAndroid() {
  return !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
}
