import 'entities/app_notification.dart';
import 'local_notification_publisher.dart';

/// Where the signed-in session is willing to present a notification.
///
/// Only [background] posts a system notification. [foreground] and [inactive]
/// present nothing inside or outside the app.
enum NotificationPresentationVisibility { foreground, background, inactive }

/// Outcome notifications the signed-in driver should see. Submission,
/// seed, and other drivers' rows are not in this set.
const Set<NotificationType> presentableNotificationTypes = {
  NotificationType.sentTransferApproved,
  NotificationType.sentTransferRejected,
  NotificationType.requestCashApproved,
  NotificationType.requestCashRejected,
  NotificationType.withdrawApproved,
  NotificationType.withdrawRejected,
};

/// Decides whether an already-stored notification is posted to the system
/// tray. It does not read or write the inbox, and it never presents inside
/// the app.
class NotificationPresentationCoordinator {
  final String signedInDriverId;
  final LocalNotificationPublisher _publisher;
  final NotificationPresentationVisibility Function() _visibility;

  final Map<String, NotificationType> _presented = {};
  final void Function(String notificationId)? onPresentFailed;
  var _disposed = false;

  NotificationPresentationCoordinator({
    required this.signedInDriverId,
    required this._publisher,
    required this._visibility,
    this.onPresentFailed,
  });

  /// Posts [notification] when the session is in the background, the row is
  /// an allowlisted outcome for the signed-in driver, and this session has
  /// not already posted that version. Foreground and inactive do nothing, and
  /// they do not count as posted. Failures from the publisher are swallowed.
  Future<void> present(AppNotification notification) async {
    if (_disposed) return;
    if (notification.driverId != signedInDriverId) return;
    if (notification.source == NotificationSource.seed) return;
    if (!presentableNotificationTypes.contains(notification.type)) return;

    final identity = notification.id;
    if (_presented[identity] == notification.type) return;
    if (_visibility() != NotificationPresentationVisibility.background) {
      return;
    }

    final replacing = _presented.containsKey(identity);
    try {
      if (replacing) {
        await _publisher.replace(notification);
      } else {
        await _publisher.show(notification);
      }
    } catch (_) {
      onPresentFailed?.call(notification.id);
      return;
    }
    if (_disposed) return;
    _presented[identity] = notification.type;
  }

  /// Drops further presentation for this session. Does not cancel tray items.
  void dispose() {
    _disposed = true;
  }
}
