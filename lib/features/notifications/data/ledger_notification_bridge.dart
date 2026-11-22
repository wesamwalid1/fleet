import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../finance/data/datasources/mock_cash_ledger.dart';
import '../../finance/domain/entities/finance_event.dart';
import '../domain/entities/app_notification.dart';
import '../domain/notification_for_finance_event.dart';
import '../domain/repositories/notification_repository.dart';

/// Turns completed ledger outcomes into stored notifications. With a real
/// backend this job moves server-side and this bridge goes away; the
/// repository then reads what the server produced.
class LedgerNotificationBridge {
  final MockCashLedger _ledger;
  final NotificationRepository _repository;
  final Set<Future<void>> _pending = {};

  /// Called after a new inbox row is stored, or an existing row's outcome
  /// type changes.
  ///
  /// Not called for a duplicate add, a same-type rewrite, a failed write,
  /// seeded rows, or an inbox load. Presentation failures stay off the write.
  Future<void> Function(AppNotification notification)? onStored;

  LedgerNotificationBridge(this._ledger, this._repository);

  void attach() => _ledger.addListener(_onEvent);

  void detach() => _ledger.removeListener(_onEvent);

  /// Completes when every notification started so far has been stored.
  Future<void> get idle => Future.wait(List.of(_pending));

  void _onEvent(FinanceEvent event) {
    final notifications = notificationsForFinanceEvent(
      event,
      nameOf: _ledger.nameOf,
    );
    final updates = financeEventUpdatesCashRequestNotification(event);
    for (final notification in notifications) {
      late final Future<void> write;
      write = _store(
        notification,
        updates: updates,
      ).whenComplete(() => _pending.remove(write));
      _pending.add(write);
    }
  }

  Future<void> _store(
    AppNotification notification, {
    required bool updates,
  }) async {
    var present = false;
    try {
      present = updates
          ? await _repository.update(notification)
          : await _repository.add(notification);
    } catch (_) {
      return;
    }
    if (!present) return;
    final notify = onStored;
    if (notify == null) return;
    try {
      await notify(notification);
    } catch (_) {
      debugPrint('notification presentation failed for ${notification.id}');
    }
  }
}
