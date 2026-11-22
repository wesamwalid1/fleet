import 'entities/app_notification.dart';

/// Result of asking the platform whether notifications may be posted.
///
/// Denial is a normal result. It is not an error and must not be thrown.
enum LocalNotificationPermission { granted, denied }

/// System notification tray. Implementations may fail; callers that sit on
/// the finance or inbox path must not let those failures escape.
abstract class LocalNotificationPublisher {
  /// Posts [notification] under [notification.id]. A later [replace] with the
  /// same id updates that tray item instead of adding another.
  Future<void> show(AppNotification notification);

  /// Updates the tray item already posted for [notification.id].
  Future<void> replace(AppNotification notification);

  Future<void> cancel(String notificationId);

  Future<void> cancelAll();

  /// Whether notifications may be posted, without showing a permission prompt.
  ///
  /// Throws when the platform does not report a result. An unavailable result
  /// is not [LocalNotificationPermission.granted].
  Future<LocalNotificationPermission> permissionStatus();

  /// Asks the platform for permission. This is the only operation that may
  /// show the Android notification prompt.
  Future<LocalNotificationPermission> requestPermission();
}
