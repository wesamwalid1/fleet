import 'package:driver_portal_app/features/finance/data/datasources/mock_cash_ledger.dart';
import 'package:driver_portal_app/features/notifications/domain/entities/app_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/repositories/notification_repository.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_opening.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const me = MockCashLedger.senderId;

  test('a current-driver row is marked read', () async {
    final repository = _Memory([_note(id: 'note-1', driverId: me)]);

    final opening = await prepareNotificationTap(
      repository: repository,
      signedInDriverId: me,
      notificationId: 'note-1',
    );

    expect(opening.outcome, NotificationTapOutcome.ready);
    expect(opening.notification?.id, 'note-1');
    expect(repository.reads, ['note-1']);
    expect(repository.items.single.read, isTrue);
  });

  test('an unknown id does not mark anything read', () async {
    final repository = _Memory([_note(id: 'note-1', driverId: me)]);

    final opening = await prepareNotificationTap(
      repository: repository,
      signedInDriverId: me,
      notificationId: 'missing',
    );

    expect(opening.outcome, NotificationTapOutcome.missing);
    expect(repository.reads, isEmpty);
    expect(repository.items.single.read, isFalse);
  });

  test('another driver row is not opened', () async {
    final repository = _Memory([
      _note(id: 'note-1', driverId: 'DR-002'),
    ], anyDriver: true);

    final opening = await prepareNotificationTap(
      repository: repository,
      signedInDriverId: me,
      notificationId: 'note-1',
    );

    expect(opening.outcome, NotificationTapOutcome.missing);
    expect(repository.reads, isEmpty);
  });

  test('a null or empty payload is not opened', () async {
    final repository = _Memory([_note(id: 'note-1', driverId: me)]);

    final empty = await prepareNotificationTap(
      repository: repository,
      signedInDriverId: me,
      notificationId: '   ',
    );

    expect(empty.outcome, NotificationTapOutcome.missing);
    expect(repository.loads, 0);
  });

  test('a read failure can be retried by a later tap', () async {
    final repository = _Memory([_note(id: 'note-1', driverId: me)])
      ..failNextRead = true;

    final failed = await prepareNotificationTap(
      repository: repository,
      signedInDriverId: me,
      notificationId: 'note-1',
    );
    expect(failed.outcome, NotificationTapOutcome.readFailed);
    expect(repository.items.single.read, isFalse);

    final retried = await prepareNotificationTap(
      repository: repository,
      signedInDriverId: me,
      notificationId: 'note-1',
    );
    expect(retried.outcome, NotificationTapOutcome.ready);
    expect(repository.items.single.read, isTrue);
  });
}

AppNotification _note({required String id, required String driverId}) {
  return AppNotification(
    id: id,
    driverId: driverId,
    type: NotificationType.sentTransferApproved,
    entityType: NotificationEntityType.transfer,
    entityId: 'T-1',
    createdAt: DateTime(2026, 10, 20, 8),
    dedupKey: id,
    source: NotificationSource.event,
    amountEgp: 40,
  );
}

class _Memory implements NotificationRepository {
  _Memory(this.items, {this.anyDriver = false});

  final List<AppNotification> items;
  final bool anyDriver;
  final List<String> reads = [];
  var loads = 0;
  var failNextRead = false;

  @override
  Future<bool> add(AppNotification notification) async => false;

  @override
  Stream<String> get changes => const Stream.empty();

  @override
  Future<List<AppNotification>> getNotifications(String driverId) async {
    loads += 1;
    if (anyDriver) return List.of(items);
    return items.where((item) => item.driverId == driverId).toList();
  }

  @override
  Future<void> markRead({required String driverId, required String id}) async {
    if (failNextRead) {
      failNextRead = false;
      throw StateError('read failed');
    }
    reads.add(id);
    final index = items.indexWhere((item) => item.id == id);
    items[index] = items[index].copyWith(read: true);
  }

  @override
  Future<bool> update(AppNotification notification) async => false;
}
