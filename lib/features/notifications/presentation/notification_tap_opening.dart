import 'package:flutter/foundation.dart';

import '../domain/entities/app_notification.dart';
import '../domain/repositories/notification_repository.dart';

/// What a system-notification tap may do with one Inbox id.
enum NotificationTapOutcome { missing, readFailed, ready }

class NotificationTapOpening {
  final NotificationTapOutcome outcome;
  final AppNotification? notification;

  const NotificationTapOpening._(this.outcome, this.notification);

  const NotificationTapOpening.missing()
    : this._(NotificationTapOutcome.missing, null);

  const NotificationTapOpening.readFailed()
    : this._(NotificationTapOutcome.readFailed, null);

  const NotificationTapOpening.ready(AppNotification notification)
    : this._(NotificationTapOutcome.ready, notification);
}

/// Loads [notificationId] from the signed-in driver's inbox and marks it read.
///
/// The id is only a lookup key. A missing row or a different driver produces
/// [NotificationTapOutcome.missing] and does not navigate. A read failure
/// leaves the row unchanged and is not treated as handled.
Future<NotificationTapOpening> prepareNotificationTap({
  required NotificationRepository repository,
  required String signedInDriverId,
  required String notificationId,
}) async {
  final id = notificationId.trim();
  if (id.isEmpty) return const NotificationTapOpening.missing();
  final items = await repository.getNotifications(signedInDriverId);
  AppNotification? match;
  for (final item in items) {
    if (item.id == id) {
      match = item;
      break;
    }
  }
  if (match == null || match.driverId != signedInDriverId) {
    return const NotificationTapOpening.missing();
  }
  try {
    await repository.markRead(driverId: signedInDriverId, id: match.id);
  } catch (_) {
    debugPrint('notification read failed for $id');
    return const NotificationTapOpening.readFailed();
  }
  return NotificationTapOpening.ready(match);
}
