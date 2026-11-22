import 'package:driver_portal_app/core/localization/localized_string.dart';
import 'package:driver_portal_app/features/notifications/domain/entities/app_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/domain/notification_presentation_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_notification_presentation.dart';

const _driver = 'DR-001';
const _other = 'DR-002';

void main() {
  late FakeLocalNotificationPublisher publisher;
  late NotificationPresentationVisibility visibility;
  late NotificationPresentationCoordinator coordinator;

  setUp(() {
    publisher = FakeLocalNotificationPublisher();
    visibility = NotificationPresentationVisibility.foreground;
    coordinator = NotificationPresentationCoordinator(
      signedInDriverId: _driver,
      publisher: publisher,
      visibility: () => visibility,
    );
  });

  AppNotification notice(
    NotificationType type, {
    String? driverId,
    String? id,
    NotificationSource source = NotificationSource.event,
    NotificationEntityType entityType = NotificationEntityType.transfer,
  }) {
    final resolvedId = id ?? '$_driver|${type.name}|entity';
    return AppNotification(
      id: resolvedId,
      driverId: driverId ?? _driver,
      type: type,
      entityType: entityType,
      entityId: 'entity',
      createdAt: DateTime(2026, 11, 19, 12),
      dedupKey: resolvedId,
      source: source,
      amountEgp: 200,
      counterpartyName: const LocalizedString(en: 'Khaled', ar: 'خالد'),
    );
  }

  test('each allowlisted outcome is published in the background', () async {
    visibility = NotificationPresentationVisibility.background;
    for (final type in presentableNotificationTypes) {
      await coordinator.present(notice(type, id: type.name));
    }

    expect(publisher.shown.map((item) => item.type).toSet(), {
      NotificationType.sentTransferApproved,
      NotificationType.sentTransferRejected,
      NotificationType.requestCashApproved,
      NotificationType.requestCashRejected,
      NotificationType.withdrawApproved,
      NotificationType.withdrawRejected,
    });
    expect(publisher.replaced, isEmpty);
  });

  test('driver-initiated submissions are ignored', () async {
    visibility = NotificationPresentationVisibility.background;
    for (final type in const [
      NotificationType.transferSent,
      NotificationType.expenseRecorded,
      NotificationType.requestCashPending,
      NotificationType.withdrawPending,
    ]) {
      await coordinator.present(notice(type));
    }

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
  });

  test('non-allowlisted types are ignored', () async {
    visibility = NotificationPresentationVisibility.background;
    for (final type in const [
      NotificationType.vaultReceiptPending,
      NotificationType.incomingTransferPending,
      NotificationType.roadExpensePending,
    ]) {
      await coordinator.present(notice(type));
    }

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
  });

  test('a demo seed is ignored even when its type is allowlisted', () async {
    visibility = NotificationPresentationVisibility.background;
    await coordinator.present(
      notice(
        NotificationType.sentTransferApproved,
        source: NotificationSource.seed,
      ),
    );

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
  });

  test('another driver is ignored', () async {
    visibility = NotificationPresentationVisibility.background;
    await coordinator.present(
      notice(NotificationType.sentTransferApproved, driverId: _other),
    );

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
  });

  test('foreground presents nothing', () async {
    visibility = NotificationPresentationVisibility.foreground;
    final item = notice(NotificationType.sentTransferApproved);
    await coordinator.present(item);

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);

    visibility = NotificationPresentationVisibility.background;
    await coordinator.present(item);
    expect(publisher.shown, hasLength(1));
  });

  test('background presents on the system publisher only', () async {
    visibility = NotificationPresentationVisibility.background;
    await coordinator.present(notice(NotificationType.sentTransferRejected));

    expect(publisher.shown, hasLength(1));
    expect(publisher.shown.single.id, contains('sentTransferRejected'));
    expect(publisher.replaced, isEmpty);
  });

  test('an inactive session presents nothing', () async {
    visibility = NotificationPresentationVisibility.inactive;
    await coordinator.present(notice(NotificationType.withdrawApproved));

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
  });

  test('the same notification is not published twice', () async {
    visibility = NotificationPresentationVisibility.background;
    final item = notice(NotificationType.requestCashApproved);
    await coordinator.present(item);
    await coordinator.present(item);

    expect(publisher.shown, hasLength(1));
    expect(publisher.replaced, isEmpty);
  });

  test('a cash-request outcome replaces the same identity', () async {
    final id = AppNotification.cashRequestDedupKey(
      driverId: _driver,
      entityId: 'RC-001',
    );
    visibility = NotificationPresentationVisibility.background;
    await coordinator.present(
      notice(
        NotificationType.requestCashApproved,
        id: id,
        entityType: NotificationEntityType.cashRequest,
      ),
    );
    await coordinator.present(
      notice(
        NotificationType.requestCashRejected,
        id: id,
        entityType: NotificationEntityType.cashRequest,
      ),
    );

    expect(publisher.shown, hasLength(1));
    expect(publisher.shown.single.type, NotificationType.requestCashApproved);
    expect(publisher.replaced, hasLength(1));
    expect(publisher.replaced.single.id, id);
    expect(
      publisher.replaced.single.type,
      NotificationType.requestCashRejected,
    );
  });

  test('a publisher failure does not escape', () async {
    visibility = NotificationPresentationVisibility.background;
    publisher.showError = StateError('tray unavailable');

    final failed = <String>[];
    coordinator = NotificationPresentationCoordinator(
      signedInDriverId: _driver,
      publisher: publisher,
      visibility: () => visibility,
      onPresentFailed: failed.add,
    );

    await expectLater(
      coordinator.present(notice(NotificationType.withdrawRejected)),
      completes,
    );
    expect(publisher.shown, isEmpty);
    expect(failed, hasLength(1));
  });

  test('a denied permission is reported without throwing', () async {
    publisher.permission = LocalNotificationPermission.denied;

    expect(
      await publisher.requestPermission(),
      LocalNotificationPermission.denied,
    );
    expect(publisher.permissionRequests, 1);
  });

  test('dispose stops later presentation', () async {
    visibility = NotificationPresentationVisibility.background;
    coordinator.dispose();
    await coordinator.present(notice(NotificationType.sentTransferApproved));

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
    expect(publisher.cancelAllCount, 0);
  });
}
