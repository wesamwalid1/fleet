import 'dart:async';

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

  testWidgets('a cold payload waits on Login and then opens once', (
    tester,
  ) async {
    final note = _note('note-1');
    final repository = await _repository([note]);
    final intents = NotificationTapIntents()..submit(note.id);
    addTearDown(repository.dispose);

    await tester.pumpWidget(_host(intents, const Text('login')));
    expect(intents.pending, note.id);
    expect(find.text('login'), findsOneWidget);

    await tester.pumpWidget(_home(intents, repository));
    await tester.pumpAndSettle();

    expect(intents.handledId, note.id);
    expect(intents.pending, isNull);
    expect(find.byKey(const Key('history-title')), findsOneWidget);
    expect(find.byKey(const Key('notification-target-notice')), findsOneWidget);
    expect((await repository.getNotifications(me)).single.read, isTrue);
    expect((await repository.getNotifications(me)).single.amountEgp, 40);

    intents.submit(note.id);
    await tester.pumpAndSettle();
    expect(intents.handledId, note.id);

    await tester.tap(find.byKey(const Key('nav-home')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-title')), findsNothing);
    expect(intents.handledId, note.id);
    expect(intents.pending, isNull);
  });

  testWidgets(
    'an unknown id does not navigate or show the unavailable notice',
    (tester) async {
      final repository = await _repository([_note('note-1')]);
      final intents = NotificationTapIntents();
      addTearDown(repository.dispose);
      await tester.pumpWidget(_home(intents, repository));
      await tester.pumpAndSettle();

      intents.submit('missing');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('history-title')), findsNothing);
      expect(find.byKey(const Key('notification-target-notice')), findsNothing);
      expect((await repository.getNotifications(me)).single.read, isFalse);
      expect(intents.handledId, isNull);
    },
  );

  testWidgets('another driver row does not navigate', (tester) async {
    final repository = await _repository([_note('note-2', driverId: 'DR-002')]);
    final intents = NotificationTapIntents();
    addTearDown(repository.dispose);
    await tester.pumpWidget(_home(intents, repository));
    await tester.pumpAndSettle();

    intents.submit('note-2');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-title')), findsNothing);
    expect(find.byKey(const Key('notification-target-notice')), findsNothing);
    expect((await repository.getNotifications('DR-002')).single.read, isFalse);
  });

  testWidgets('a second tap while the first is opening is ignored', (
    tester,
  ) async {
    final first = _note('note-1');
    final second = _note('note-2', entityId: 'T-2');
    final inner = await _repository([first, second]);
    final store = _Gated(inner, hold: true);
    final intents = NotificationTapIntents();
    addTearDown(inner.dispose);
    await tester.pumpWidget(_home(intents, store));
    await tester.pumpAndSettle();

    intents.submit(first.id);
    await _until(tester, () => store.reads == 1);
    intents.submit(second.id);
    store.release();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-title')), findsOneWidget);
    final rows = await inner.getNotifications(me);
    expect(rows.singleWhere((row) => row.id == first.id).read, isTrue);
    expect(rows.singleWhere((row) => row.id == second.id).read, isFalse);
  });

  testWidgets('a failed read does not navigate and a later tap can retry', (
    tester,
  ) async {
    final note = _note('note-1');
    final inner = await _repository([note]);
    final store = _Gated(inner)..failOnce = true;
    final intents = NotificationTapIntents();
    addTearDown(inner.dispose);
    await tester.pumpWidget(_home(intents, store));
    await tester.pumpAndSettle();

    intents.submit(note.id);
    await _until(tester, () => store.reads == 1);

    expect(find.byKey(const Key('history-title')), findsNothing);
    expect(find.byKey(const Key('notification-target-notice')), findsNothing);
    expect((await inner.getNotifications(me)).single.read, isFalse);
    expect(intents.handledId, isNull);

    intents.submit(note.id);
    await tester.pumpAndSettle();

    expect(intents.handledId, note.id);
    expect(find.byKey(const Key('history-title')), findsOneWidget);
    expect(find.byKey(const Key('notification-target-notice')), findsOneWidget);
    expect((await inner.getNotifications(me)).single.read, isTrue);
  });

  testWidgets('logout during an in-flight read does not navigate', (
    tester,
  ) async {
    final note = _note('note-1');
    final inner = await _repository([note]);
    final store = _Gated(inner, hold: true);
    final intents = NotificationTapIntents();
    addTearDown(inner.dispose);
    await tester.pumpWidget(_home(intents, store));
    await tester.pumpAndSettle();

    intents.submit(note.id);
    await _until(tester, () => store.reads == 1);
    final generation = intents.generation;
    intents.clearSession();
    await tester.pumpWidget(_home(intents, store));
    await tester.pumpAndSettle();
    store.release();
    await tester.pumpAndSettle();

    expect(intents.generation, isNot(generation));
    expect(intents.handledId, isNull);
    expect(intents.pending, isNull);
    expect(find.byKey(const Key('history-title')), findsNothing);
    expect(find.byKey(const Key('notification-target-notice')), findsNothing);
  });

  testWidgets(
    'disposing Home does not cancel tray notifications or the holder',
    (tester) async {
      final publisher = FakeLocalNotificationPublisher();
      final intents = NotificationTapIntents();
      final repository = await _repository(const []);
      addTearDown(repository.dispose);
      await tester.pumpWidget(_home(intents, repository, publisher: publisher));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_host(intents, const Text('gone')));

      expect(publisher.cancelAllCount, 0);
      intents.submit('note-9');
      expect(intents.pending, 'note-9');
    },
  );
}

Future<void> _until(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 30 && !ready(); i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(ready(), isTrue);
}

Widget _host(NotificationTapIntents intents, Widget child) {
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
      home: child,
    ),
  );
}

Widget _home(
  NotificationTapIntents intents,
  NotificationRepository repository, {
  LocalNotificationPublisher? publisher,
}) {
  return _host(
    intents,
    HomeScope(
      now: () => DateTime(2026, 10, 20, 9),
      seedApprovals: false,
      notificationRepository: repository,
      notificationPublisher: publisher,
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

AppNotification _note(
  String id, {
  String driverId = MockCashLedger.senderId,
  String entityId = 'T-1',
}) {
  return AppNotification(
    id: id,
    driverId: driverId,
    type: NotificationType.sentTransferApproved,
    entityType: NotificationEntityType.transfer,
    entityId: entityId,
    createdAt: DateTime(2026, 10, 20, 8),
    dedupKey: id,
    source: NotificationSource.event,
    amountEgp: 40,
  );
}

class _Gated implements NotificationRepository {
  _Gated(this.inner, {this.hold = false});

  final NotificationRepository inner;
  final bool hold;
  final Completer<void> _gate = Completer<void>();
  var reads = 0;
  var failOnce = false;
  var _held = false;

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<bool> add(AppNotification notification) => inner.add(notification);

  @override
  Stream<String> get changes => inner.changes;

  @override
  Future<List<AppNotification>> getNotifications(String driverId) =>
      inner.getNotifications(driverId);

  @override
  Future<void> markRead({required String driverId, required String id}) async {
    reads += 1;
    if (failOnce) {
      failOnce = false;
      throw StateError('read failed');
    }
    if (hold && !_held) {
      _held = true;
      await _gate.future;
    }
    await inner.markRead(driverId: driverId, id: id);
  }

  @override
  Future<bool> update(AppNotification notification) =>
      inner.update(notification);
}
