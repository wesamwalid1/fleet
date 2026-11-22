import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../l10n/app_localizations.dart';
import '../../history/domain/repositories/history_repository.dart';
import 'debug_app_task.dart';
import '../domain/entities/app_notification.dart';
import '../domain/local_notification_publisher.dart';
import '../domain/repositories/notification_repository.dart';

/// One reusable inbox row for the debug system-notification check.
///
/// [entityId] is the approved vault receipt already present in History.
/// [NotificationType.sentTransferApproved] is the existing resolver branch
/// that opens a History entry by that id. This does not write the ledger.
class DebugHistoryNotification {
  static const id = 'debug-history-probe';
  static const dedupKey = 'debug-history-probe';
  static const entityId = 'DSB-2025-0301';
  static const amountEgp = 3000;

  /// Compile-time switch for a release APK that includes this tool.
  ///
  /// Normal release builds leave it false. A test APK enables it with
  /// `--dart-define=ENABLE_NOTIFICATION_TEST_TOOL=true`.
  static const notificationTestTool = bool.fromEnvironment(
    'ENABLE_NOTIFICATION_TEST_TOOL',
    defaultValue: false,
  );

  /// Debug builds, and release builds compiled with [notificationTestTool].
  static const showTestNotification = kDebugMode || notificationTestTool;

  /// The same rule as [showTestNotification], with the two inputs named.
  static bool showFor({required bool debugMode, required bool testTool}) =>
      debugMode || testTool;

  static AppNotification create({
    required String driverId,
    required DateTime createdAt,
  }) {
    return AppNotification(
      id: id,
      driverId: driverId,
      type: NotificationType.sentTransferApproved,
      entityType: NotificationEntityType.vaultReceipt,
      entityId: entityId,
      createdAt: createdAt,
      dedupKey: dedupKey,
      source: NotificationSource.event,
      amountEgp: amountEgp,
    );
  }

  /// Stores one inbox row for [driverId] and posts it on the real publisher.
  ///
  /// A second call keeps the same row and posts the same id again. The
  /// publisher payload is [AppNotification.id]. History is only read.
  /// After a successful post, [background] moves Android to the background.
  static Future<void> send({
    required NotificationRepository notifications,
    required HistoryRepository history,
    required LocalNotificationPublisher publisher,
    required String driverId,
    required DateTime createdAt,
    DebugAppTask? background,
  }) async {
    final entries = await history.getHistory(driverId);
    final record = entries.any((entry) => entry.id == entityId);
    if (!record) {
      throw StateError('debug history record is missing');
    }
    final notification = create(driverId: driverId, createdAt: createdAt);
    await notifications.add(notification);
    await publisher.show(notification);
    await (background ?? DebugAppTask()).moveToBackground();
  }
}

/// Profile row for [DebugHistoryNotification].
///
/// Shown for a debug build or a release build compiled with
/// [DebugHistoryNotification.notificationTestTool].
class DebugSendTestNotificationRow extends StatelessWidget {
  final VoidCallback onPressed;

  const DebugSendTestNotificationRow({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    if (!DebugHistoryNotification.showTestNotification) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    return InkWell(
      key: const Key('profile-debug-notification'),
      onTap: onPressed,
      highlightColor: palette.title.withValues(alpha: 0.06),
      splashColor: palette.title.withValues(alpha: 0.08),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 20,
                color: palette.muted,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  l10n.debugSendTestNotification,
                  style: AppTextStyles.body.copyWith(color: palette.title),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
