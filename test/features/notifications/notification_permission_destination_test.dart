import 'package:driver_portal_app/core/session/home_scope.dart';
import 'package:driver_portal_app/features/finance/data/datasources/mock_cash_ledger.dart';
import 'package:driver_portal_app/features/notifications/data/datasources/mock_notification_seed.dart';
import 'package:driver_portal_app/features/notifications/data/datasources/notification_local_data_source.dart';
import 'package:driver_portal_app/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:driver_portal_app/features/notifications/domain/entities/app_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/domain/repositories/notification_repository.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_intents.dart';
import 'package:driver_portal_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_notification_presentation.dart';

void main() {
  const me = MockCashLedger.senderId;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('a history tap does not cover History, then Home may explain', (
    tester,
  ) async {
    final note = _historyNote('note-1');
    final repository = await _repository([note]);
    final intents = NotificationTapIntents()..submit(note.id);
    final publisher = _denied();
    addTearDown(repository.dispose);

    await tester.pumpWidget(_home(intents, repository, publisher));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-title')), findsOneWidget);
    expect(find.text('Allow notifications.'), findsNothing);
    expect(intents.handledId, note.id);
    expect(publisher.permissionRequests, 0);

    await tester.tap(find.byKey(const Key('nav-home')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-title')), findsNothing);
    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(publisher.permissionRequests, 0);

    await tester.pumpAndSettle();
    expect(find.text('Allow notifications.'), findsOneWidget);
  });

  testWidgets('an approval tap does not cover the destination sheet', (
    tester,
  ) async {
    final note = _approvalNote('note-approval');
    final repository = await _repository([note]);
    final intents = NotificationTapIntents()..submit(note.id);
    final publisher = _denied();
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      _home(intents, repository, publisher, seedApprovals: true),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('approval-close')), findsOneWidget);
    expect(find.text('Allow notifications.'), findsNothing);
    expect(intents.handledId, note.id);

    await tester.tap(find.byKey(const Key('approval-close')));
    await tester.pumpAndSettle();
    expect(find.text('Allow notifications.'), findsNothing);

    await tester.tap(find.byKey(const Key('nav-home')));
    await tester.pumpAndSettle();
    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets('a missing notification does not block the explanation', (
    tester,
  ) async {
    final repository = await _repository(const []);
    final intents = NotificationTapIntents()..submit('missing');
    final publisher = _denied();
    addTearDown(repository.dispose);

    await tester.pumpWidget(_home(intents, repository, publisher));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-title')), findsNothing);
    expect(find.byKey(const Key('approval-close')), findsNothing);
    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(intents.handledId, isNull);
    expect(intents.pending, isNull);
    expect(intents.busy, isFalse);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets('a failed mark-read does not block the explanation', (
    tester,
  ) async {
    final note = _historyNote('note-1');
    final inner = await _repository([note]);
    final repository = _ReadFails(inner);
    final intents = NotificationTapIntents()..submit(note.id);
    final publisher = _denied();
    addTearDown(inner.dispose);

    await tester.pumpWidget(_home(intents, repository, publisher));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-title')), findsNothing);
    expect(find.text('Allow notifications.'), findsOneWidget);
    expect((await inner.getNotifications(me)).single.read, isFalse);
    expect(intents.handledId, isNull);
    expect(intents.busy, isFalse);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets(
    'a tap while the explanation is open keeps the tap and dismisses',
    (tester) async {
      final note = _historyNote('note-1');
      final repository = await _repository([note]);
      final intents = NotificationTapIntents();
      final publisher = _denied();
      addTearDown(repository.dispose);

      await tester.pumpWidget(_home(intents, repository, publisher));
      await tester.pumpAndSettle();
      expect(find.text('Allow notifications.'), findsOneWidget);

      intents.submit(note.id);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('history-title')), findsOneWidget);
      expect(find.text('Allow notifications.'), findsNothing);
      expect(intents.handledId, note.id);
      expect(publisher.permissionRequests, 0);

      await tester.tap(find.byKey(const Key('nav-home')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('history-title')), findsNothing);
      expect(find.text('Allow notifications.'), findsNothing);
      expect(publisher.permissionRequests, 0);
    },
  );
}

FakeLocalNotificationPublisher _denied() {
  return FakeLocalNotificationPublisher()
    ..status = LocalNotificationPermission.denied;
}

Widget _home(
  NotificationTapIntents intents,
  NotificationRepository repository,
  FakeLocalNotificationPublisher publisher, {
  bool seedApprovals = false,
}) {
  return RepositoryProvider<NotificationTapIntents>.value(
    value: intents,
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeScope(
        now: () => DateTime(2026, 10, 20, 9),
        seedApprovals: seedApprovals,
        notificationRepository: repository,
        notificationPublisher: publisher,
        notificationSdkInt: () => 33,
        mockNetworkDelay: Duration.zero,
      ),
    ),
  );
}

Future<NotificationRepositoryImpl> _repository(
  List<AppNotification> notes,
) async {
  final repository = NotificationRepositoryImpl(
    SharedPreferencesNotificationDataSource(),
    seedFor: MockNotificationSeed.none,
  );
  for (final note in notes) {
    await repository.add(note);
  }
  return repository;
}

AppNotification _historyNote(String id) {
  return AppNotification(
    id: id,
    driverId: MockCashLedger.senderId,
    type: NotificationType.sentTransferApproved,
    entityType: NotificationEntityType.transfer,
    entityId: 'T-missing',
    createdAt: DateTime(2026, 10, 20, 8),
    dedupKey: id,
    source: NotificationSource.event,
    amountEgp: 40,
  );
}

AppNotification _approvalNote(String id) {
  return AppNotification(
    id: id,
    driverId: MockCashLedger.senderId,
    type: NotificationType.vaultReceiptPending,
    entityType: NotificationEntityType.vaultReceipt,
    entityId: 'DSB-2025-0441',
    createdAt: DateTime(2026, 10, 20, 8),
    dedupKey: id,
    source: NotificationSource.event,
    amountEgp: 2000,
  );
}

class _ReadFails implements NotificationRepository {
  final NotificationRepository _inner;

  _ReadFails(this._inner);

  @override
  Future<bool> add(AppNotification notification) => _inner.add(notification);

  @override
  Stream<String> get changes => _inner.changes;

  @override
  Future<List<AppNotification>> getNotifications(String driverId) =>
      _inner.getNotifications(driverId);

  @override
  Future<void> markRead({required String driverId, required String id}) {
    throw StateError('read failed');
  }

  @override
  Future<bool> update(AppNotification notification) =>
      _inner.update(notification);
}
