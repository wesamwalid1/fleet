import '../domain/entities/app_notification.dart';
import '../domain/local_notification_publisher.dart';

/// Publisher for tests and hosts that are not Android.
///
/// Every operation succeeds and changes nothing.
class NoopLocalNotificationPublisher implements LocalNotificationPublisher {
  const NoopLocalNotificationPublisher();

  @override
  Future<void> show(AppNotification notification) async {}

  @override
  Future<void> replace(AppNotification notification) async {}

  @override
  Future<void> cancel(String notificationId) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<LocalNotificationPermission> permissionStatus() async {
    return LocalNotificationPermission.granted;
  }

  @override
  Future<LocalNotificationPermission> requestPermission() async {
    return LocalNotificationPermission.granted;
  }
}
