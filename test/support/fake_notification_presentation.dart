import 'package:driver_portal_app/features/notifications/domain/entities/app_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';

class FakeLocalNotificationPublisher implements LocalNotificationPublisher {
  final List<AppNotification> shown = [];
  final List<AppNotification> replaced = [];
  final List<String> cancelled = [];
  var cancelAllCount = 0;
  var permissionRequests = 0;
  var statusReads = 0;
  var permission = LocalNotificationPermission.granted;
  var status = LocalNotificationPermission.granted;
  Object? statusError;
  Object? permissionError;
  Object? showError;
  Object? replaceError;
  Object? cancelAllError;

  @override
  Future<void> show(AppNotification notification) async {
    if (showError != null) throw showError!;
    shown.add(notification);
  }

  @override
  Future<void> replace(AppNotification notification) async {
    if (replaceError != null) throw replaceError!;
    replaced.add(notification);
  }

  @override
  Future<void> cancel(String notificationId) async {
    cancelled.add(notificationId);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount += 1;
    if (cancelAllError != null) throw cancelAllError!;
  }

  @override
  Future<LocalNotificationPermission> permissionStatus() async {
    statusReads += 1;
    final error = statusError;
    if (error != null) throw error;
    return status;
  }

  @override
  Future<LocalNotificationPermission> requestPermission() async {
    permissionRequests += 1;
    final error = permissionError;
    if (error != null) throw error;
    return permission;
  }
}
