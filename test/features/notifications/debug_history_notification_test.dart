import 'package:driver_portal_app/features/approvals/domain/entities/approval_item.dart';
import 'package:driver_portal_app/features/approvals/domain/repositories/approval_repository.dart';
import 'package:driver_portal_app/features/finance/data/datasources/mock_cash_ledger.dart';
import 'package:driver_portal_app/features/history/data/repositories/history_repository_impl.dart';
import 'package:driver_portal_app/features/history/domain/entities/history_entry.dart';
import 'package:driver_portal_app/features/history/domain/repositories/history_repository.dart';
import 'package:driver_portal_app/features/notifications/data/android_local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/data/datasources/mock_notification_seed.dart';
import 'package:driver_portal_app/features/notifications/data/datasources/notification_local_data_source.dart';
import 'package:driver_portal_app/features/notifications/data/notification_tap_source.dart';
import 'package:driver_portal_app/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:driver_portal_app/features/notifications/debug/debug_app_task.dart';
import 'package:driver_portal_app/features/notifications/debug/debug_history_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/entities/app_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/entities/notification_destination.dart';
import 'package:driver_portal_app/features/notifications/domain/notification_presentation_coordinator.dart';
import 'package:driver_portal_app/features/notifications/domain/repositories/notification_repository.dart';
import 'package:driver_portal_app/features/notifications/domain/usecases/resolve_notification_destination.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_intents.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_opening.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_text.dart';
import 'package:driver_portal_app/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_notification_presentation.dart';

void main() {
  const driver = MockCashLedger.senderId;
  final createdAt = DateTime(2026, 11, 21, 9);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('a debug build shows the notification test tool', () {
    expect(kDebugMode, isTrue);
    expect(
      DebugHistoryNotification.showFor(
        debugMode: true,
        testTool: DebugHistoryNotification.notificationTestTool,
      ),
      isTrue,
    );
    expect(DebugHistoryNotification.showTestNotification, isTrue);
  });

  test('release visibility is the compile-time notification test flag', () {
    const defined = bool.fromEnvironment(
      'ENABLE_NOTIFICATION_TEST_TOOL',
      defaultValue: false,
    );
    expect(DebugHistoryNotification.notificationTestTool, defined);
    expect(
      DebugHistoryNotification.showTestNotification,
      DebugHistoryNotification.showFor(
        debugMode: kDebugMode,
        testTool: defined,
      ),
    );
    expect(
      DebugHistoryNotification.showFor(debugMode: false, testTool: defined),
      defined,
    );
    expect(
      DebugHistoryNotification.showFor(debugMode: false, testTool: false),
      isFalse,
    );
    expect(
      DebugHistoryNotification.showFor(debugMode: false, testTool: true),
      isTrue,
    );
  });

  testWidgets('the debug row is present in a debug build', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(home: DebugSendTestNotificationRow(onPressed: () => taps += 1)),
    );

    expect(find.text('Send test notification'), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-debug-notification')));
    expect(taps, 1);
  });

  test('the shade copy is the localized test title and body', () {
    final notification = DebugHistoryNotification.create(
      driverId: driver,
      createdAt: createdAt,
    );
    final en = lookupAppLocalizations(const Locale('en'));
    final ar = lookupAppLocalizations(const Locale('ar'));

    expect(notificationTitle(en, notification, 'en'), 'Test notification');
    expect(
      notificationBody(en, notification, 'en'),
      'Tap to open this record in History.',
    );
    expect(notificationTitle(ar, notification, 'ar'), 'إشعار تجريبي');
    expect(
      notificationBody(ar, notification, 'ar'),
      'اضغط لفتح هذا السجل في سجل الحركات.',
    );
  });

  test(
    'sending stores one inbox row and posts that id as the payload',
    () async {
      final ledger = _seededLedger();
      final notifications = _inbox();
      final client = _PayloadClient();
      final publisher = AndroidLocalNotificationPublisher(
        client: client,
        titleOf: (notification) => notification.id,
        bodyOf: (notification) => notification.entityId,
        isAndroid: () => true,
      );
      final before = _LedgerSnapshot.of(ledger);

      await DebugHistoryNotification.send(
        notifications: notifications,
        history: HistoryRepositoryImpl(ledger, networkDelay: Duration.zero),
        publisher: publisher,
        driverId: driver,
        createdAt: createdAt,
      );

      final stored = await notifications.getNotifications(driver);
      expect(stored, hasLength(1));
      expect(stored.single.id, DebugHistoryNotification.id);
      expect(stored.single.driverId, driver);
      expect(stored.single.entityId, DebugHistoryNotification.entityId);
      expect(stored.single.read, isFalse);
      expect(client.payloads, [DebugHistoryNotification.id]);
      expect(before.sameAs(ledger), isTrue);
    },
  );

  test('the stored row resolves to the existing History record', () async {
    final ledger = _seededLedger();
    final notification = DebugHistoryNotification.create(
      driverId: driver,
      createdAt: createdAt,
    );
    final destination = await ResolveNotificationDestination(
      approvals: _UntouchedApprovals(),
      history: HistoryRepositoryImpl(ledger, networkDelay: Duration.zero),
    )(notification);

    expect(destination, isA<ShowHistoryEntry>());
    final history = destination as ShowHistoryEntry;
    expect(history.entryId, DebugHistoryNotification.entityId);
    expect(history.alreadyHandled, isFalse);
  });

  test(
    'warm and cold taps use the existing source and ownership checks',
    () async {
      final notifications = _inbox();
      final ledger = _seededLedger();
      await DebugHistoryNotification.send(
        notifications: notifications,
        history: HistoryRepositoryImpl(ledger, networkDelay: Duration.zero),
        publisher: FakeLocalNotificationPublisher(),
        driverId: driver,
        createdAt: createdAt,
      );

      final cold = NotificationTapIntents();
      final coldSource = NotificationTapSource(
        submit: cold.submit,
        readLaunchDetails: () async => const NotificationTapEvent(
          payload: DebugHistoryNotification.id,
          selected: true,
        ),
      );
      await coldSource.captureColdStart();
      expect(cold.pending, DebugHistoryNotification.id);

      final warm = NotificationTapIntents();
      NotificationTapSource(
        submit: warm.submit,
        readLaunchDetails: () async => null,
      ).onResponse(
        const NotificationTapEvent(
          payload: DebugHistoryNotification.id,
          selected: true,
        ),
      );
      final claim = warm.claim();
      expect(claim?.id, DebugHistoryNotification.id);

      final opening = await prepareNotificationTap(
        repository: notifications,
        signedInDriverId: driver,
        notificationId: claim!.id,
      );
      expect(opening.outcome, NotificationTapOutcome.ready);
      expect(opening.notification!.id, DebugHistoryNotification.id);
      expect(
        (await notifications.getNotifications(driver)).single.read,
        isTrue,
      );

      final foreign = await prepareNotificationTap(
        repository: _FixedInbox(
          DebugHistoryNotification.create(
            driverId: 'DR-002',
            createdAt: createdAt,
          ),
        ),
        signedInDriverId: driver,
        notificationId: DebugHistoryNotification.id,
      );
      expect(foreign.outcome, NotificationTapOutcome.missing);
    },
  );

  test('repeating the action keeps a single inbox row', () async {
    final notifications = _inbox();
    final history = HistoryRepositoryImpl(
      _seededLedger(),
      networkDelay: Duration.zero,
    );
    final publisher = FakeLocalNotificationPublisher();

    await DebugHistoryNotification.send(
      notifications: notifications,
      history: history,
      publisher: publisher,
      driverId: driver,
      createdAt: createdAt,
    );
    await DebugHistoryNotification.send(
      notifications: notifications,
      history: history,
      publisher: publisher,
      driverId: driver,
      createdAt: createdAt.add(const Duration(minutes: 5)),
    );

    final stored = await notifications.getNotifications(driver);
    expect(stored, hasLength(1));
    expect(stored.single.id, DebugHistoryNotification.id);
    expect(stored.single.createdAt, createdAt);
    expect(publisher.shown, hasLength(2));
    expect(
      publisher.shown.every((item) => item.id == stored.single.id),
      isTrue,
    );
  });

  test(
    'a missing history record does not write the inbox or the publisher',
    () async {
      final notifications = _inbox();
      final publisher = FakeLocalNotificationPublisher();

      await expectLater(
        DebugHistoryNotification.send(
          notifications: notifications,
          history: _EmptyHistory(),
          publisher: publisher,
          driverId: driver,
          createdAt: createdAt,
        ),
        throwsStateError,
      );

      expect(await notifications.getNotifications(driver), isEmpty);
      expect(publisher.shown, isEmpty);
    },
  );

  test('foreground suppression still drops the debug notification', () async {
    final publisher = FakeLocalNotificationPublisher();
    final coordinator = NotificationPresentationCoordinator(
      signedInDriverId: driver,
      publisher: publisher,
      visibility: () => NotificationPresentationVisibility.foreground,
    );

    await coordinator.present(
      DebugHistoryNotification.create(driverId: driver, createdAt: createdAt),
    );

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
  });

  test('a successful post moves the app to the background once', () async {
    final background = _Background();
    final publisher = FakeLocalNotificationPublisher();

    await DebugHistoryNotification.send(
      notifications: _inbox(),
      history: HistoryRepositoryImpl(
        _seededLedger(),
        networkDelay: Duration.zero,
      ),
      publisher: publisher,
      driverId: driver,
      createdAt: createdAt,
      background: background.task,
    );

    expect(publisher.shown, hasLength(1));
    expect(background.calls, 1);
  });

  test('a failed post does not move the app to the background', () async {
    final background = _Background();
    final publisher = FakeLocalNotificationPublisher()
      ..showError = StateError('shade');

    await expectLater(
      DebugHistoryNotification.send(
        notifications: _inbox(),
        history: HistoryRepositoryImpl(
          _seededLedger(),
          networkDelay: Duration.zero,
        ),
        publisher: publisher,
        driverId: driver,
        createdAt: createdAt,
        background: background.task,
      ),
      throwsStateError,
    );

    expect(background.calls, 0);
  });

  test('a non-Android host does not call the task channel', () async {
    var invoked = 0;
    final task = DebugAppTask(
      isAndroid: () => false,
      invoke: () async {
        invoked += 1;
      },
    );

    await task.moveToBackground();

    expect(invoked, 0);
  });

  test(
    'an Android host asks the task channel once and ignores failures',
    () async {
      var invoked = 0;
      final task = DebugAppTask(
        isAndroid: () => true,
        invoke: () async {
          invoked += 1;
          throw StateError('no activity');
        },
      );

      await task.moveToBackground();

      expect(invoked, 1);
    },
  );
}

Widget _app({required Widget home}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: home),
  );
}

MockCashLedger _seededLedger() {
  final ledger = MockCashLedger(senderBalanceEgp: 2200, maxLimitEgp: 5000);
  ledger.seedDriverApprovals();
  return ledger;
}

NotificationRepositoryImpl _inbox() {
  return NotificationRepositoryImpl(
    SharedPreferencesNotificationDataSource(),
    seedFor: MockNotificationSeed.none,
  );
}

class _Background {
  var calls = 0;

  late final DebugAppTask task = DebugAppTask(
    isAndroid: () => true,
    invoke: () async {
      calls += 1;
    },
  );
}

class _LedgerSnapshot {
  final int balance;
  final int transfers;
  final int receipts;
  final int expenses;
  final int requests;
  final int transactions;
  var changes = 0;

  _LedgerSnapshot.of(MockCashLedger ledger)
    : balance = ledger.balanceOf(MockCashLedger.senderId),
      transfers = ledger.transfers.length,
      receipts = ledger.custodyReceipts.length,
      expenses = ledger.expenses.length,
      requests = ledger.cashRequests.length,
      transactions = ledger.transactions.length {
    ledger.changes.listen((_) => changes += 1);
  }

  bool sameAs(MockCashLedger ledger) {
    return changes == 0 &&
        ledger.balanceOf(MockCashLedger.senderId) == balance &&
        ledger.transfers.length == transfers &&
        ledger.custodyReceipts.length == receipts &&
        ledger.expenses.length == expenses &&
        ledger.cashRequests.length == requests &&
        ledger.transactions.length == transactions;
  }
}

class _EmptyHistory implements HistoryRepository {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<HistoryEntry>> getHistory(String driverId) async => const [];
}

class _FixedInbox implements NotificationRepository {
  final AppNotification row;

  _FixedInbox(this.row);

  @override
  Future<bool> add(AppNotification notification) async => false;

  @override
  Stream<String> get changes => const Stream.empty();

  @override
  Future<List<AppNotification>> getNotifications(String driverId) async {
    return [row];
  }

  @override
  Future<void> markRead({required String driverId, required String id}) async {}

  @override
  Future<bool> update(AppNotification notification) async => false;
}

class _UntouchedApprovals implements ApprovalRepository {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<void> approveIncomingTransfer({
    required String driverId,
    required String transferId,
    DateTime? finalizedAt,
  }) {
    throw StateError('approval mutation');
  }

  @override
  Future<void> approveVaultReceipt({
    required String driverId,
    required String receiptId,
    DateTime? finalizedAt,
  }) {
    throw StateError('approval mutation');
  }

  @override
  Future<void> confirmRoadExpense({
    required String driverId,
    required String approvalId,
    DateTime? finalizedAt,
  }) {
    throw StateError('approval mutation');
  }

  @override
  Future<void> declineIncomingTransfer({
    required String driverId,
    required String transferId,
    DateTime? finalizedAt,
  }) {
    throw StateError('approval mutation');
  }

  @override
  Future<List<ApprovalItem>> getApprovals(String driverId) async => const [];

  @override
  Future<int> getAvailableBalance(String driverId) async => 0;

  @override
  Future<void> rejectRoadExpense({
    required String driverId,
    required String approvalId,
    DateTime? finalizedAt,
  }) {
    throw StateError('approval mutation');
  }
}

class _PayloadClient implements AndroidNotificationClient {
  final List<String> payloads = [];

  @override
  Future<bool?> areNotificationsEnabled() async => true;

  @override
  Future<void> cancel({required int id}) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> createChannel({
    required String id,
    required String name,
    required String importance,
  }) async {}

  @override
  Future<void> initialize({required String icon}) async {}

  @override
  Future<bool?> requestNotificationsPermission() async => true;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
    required String channelId,
    required String channelName,
    required String icon,
    required String importance,
    required String priority,
  }) async {
    payloads.add(payload);
  }
}
