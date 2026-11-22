import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'android_local_notification_publisher.dart';
import 'notification_tap_source.dart';

/// Plugin-backed [AndroidNotificationClient].
///
/// Channel importance and notification priority are high. Initialization does
/// not request permission.
class FlutterAndroidNotificationClient implements AndroidNotificationClient {
  final FlutterLocalNotificationsPlugin _plugin;
  AndroidFlutterLocalNotificationsPlugin? _android;

  /// Set before [initialize] so a warm tap reaches the pending-intent holder.
  void Function(NotificationTapEvent event)? onSelected;

  FlutterAndroidNotificationClient([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin get _ready {
    final android = _android;
    if (android == null) {
      throw StateError('Android notifications are not initialized.');
    }
    return android;
  }

  @override
  Future<void> initialize({required String icon}) async {
    // A completed setup already registered the warm callback. A throw leaves
    // this unset, so a later attempt can register it.
    if (_android != null) return;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) {
      throw StateError('Android notifications plugin is unavailable.');
    }
    await android.initialize(
      settings: AndroidInitializationSettings(icon),
      onDidReceiveNotificationResponse: _onResponse,
    );
    _android = android;
  }

  /// The intent that started this process. The plugin does not clear it.
  Future<NotificationTapEvent?> readLaunchDetails() async {
    final android =
        _android ??
        _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
    if (android == null) {
      throw StateError('Android notifications plugin is unavailable.');
    }
    final details = await android.getNotificationAppLaunchDetails();
    if (details == null) return null;
    final response = details.notificationResponse;
    return NotificationTapEvent(
      payload: response?.payload,
      selected:
          response?.notificationResponseType ==
          NotificationResponseType.selectedNotification,
      launched: details.didNotificationLaunchApp,
    );
  }

  void _onResponse(NotificationResponse response) {
    try {
      onSelected?.call(
        NotificationTapEvent(
          payload: response.payload,
          selected:
              response.notificationResponseType ==
              NotificationResponseType.selectedNotification,
        ),
      );
    } catch (_) {
      debugPrint('notification tap failed');
    }
  }

  @override
  Future<void> createChannel({
    required String id,
    required String name,
    required String importance,
  }) {
    return _ready.createNotificationChannel(
      AndroidNotificationChannel(id, name, importance: _importance(importance)),
    );
  }

  @override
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
  }) {
    return _ready.show(
      id: id,
      title: title,
      body: body,
      payload: payload,
      notificationDetails: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: _importance(importance),
        priority: _priority(priority),
        icon: icon,
      ),
    );
  }

  @override
  Future<void> cancel({required int id}) => _ready.cancel(id: id);

  @override
  Future<void> cancelAll() => _ready.cancelAll();

  @override
  Future<bool?> requestNotificationsPermission() =>
      _ready.requestNotificationsPermission();

  @override
  Future<bool?> areNotificationsEnabled() {
    final android =
        _android ??
        _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
    if (android == null) {
      throw StateError('Android notifications plugin is unavailable.');
    }
    return android.areNotificationsEnabled();
  }
}

Importance _importance(String value) {
  if (value == AndroidLocalNotificationPublisher.high) return Importance.high;
  throw ArgumentError.value(value, 'importance', 'expected high');
}

Priority _priority(String value) {
  if (value == AndroidLocalNotificationPublisher.high) return Priority.high;
  throw ArgumentError.value(value, 'priority', 'expected high');
}
