import 'package:driver_portal_app/features/finance/data/datasources/mock_cash_ledger.dart';
import 'package:driver_portal_app/features/notifications/data/datasources/mock_notification_seed.dart';
import 'package:driver_portal_app/features/notifications/data/datasources/notification_local_data_source.dart';
import 'package:driver_portal_app/features/notifications/data/ledger_notification_bridge.dart';
import 'package:driver_portal_app/features/notifications/data/noop_local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/data/notification_host.dart';
import 'package:driver_portal_app/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:driver_portal_app/features/notifications/domain/entities/app_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/domain/notification_presentation_coordinator.dart';
import 'package:driver_portal_app/features/notifications/domain/repositories/notification_repository.dart';
import 'package:driver_portal_app/features/notifications/presentation/app_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/presentation/bloc/notifications_bloc.dart';
import 'package:driver_portal_app/features/notifications/presentation/bloc/notifications_event.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_notification_presentation.dart';

const _me = MockCashLedger.senderId;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('an unknown lifecycle state does not present', () {
    expect(
      presentationVisibilityFor(null),
      NotificationPresentationVisibility.inactive,
    );
    expect(
      presentationVisibilityFor(AppLifecycleState.resumed),
      NotificationPresentationVisibility.foreground,
    );
    expect(
      presentationVisibilityFor(AppLifecycleState.inactive),
      NotificationPresentationVisibility.inactive,
    );
    expect(
      presentationVisibilityFor(AppLifecycleState.paused),
      NotificationPresentationVisibility.background,
    );
    expect(
      presentationVisibilityFor(AppLifecycleState.hidden),
      NotificationPresentationVisibility.background,
    );
    expect(
      presentationVisibilityFor(AppLifecycleState.detached),
      NotificationPresentationVisibility.inactive,
    );
  });

  test('the allowlist is the six outcome types', () {
    expect(presentableNotificationTypes, {
      NotificationType.sentTransferApproved,
      NotificationType.sentTransferRejected,
      NotificationType.requestCashApproved,
      NotificationType.requestCashRejected,
      NotificationType.withdrawApproved,
      NotificationType.withdrawRejected,
    });
  });

  test('widget tests do not construct the Android publisher', () {
    // The test binding reports Android. The real host does not.
    expect(defaultTargetPlatform, TargetPlatform.android);
    expect(hostIsAndroid, isFalse);
    final services = createAppNotificationServices(
      localeOf: () => const Locale('en'),
    );
    expect(services.publisher, isA<NoopLocalNotificationPublisher>());
  });

  test('rewriting an existing eligible record does not publish', () async {
    final ledger = MockCashLedger(senderBalanceEgp: 8000, maxLimitEgp: 20000);
    final repository = _repository();
    final key = AppNotification.cashRequestDedupKey(
      driverId: _me,
      entityId: 'RC-001',
    );
    final createdAt = DateTime(2026, 11, 1, 8);
    expect(
      await repository.add(
        AppNotification(
          id: key,
          driverId: _me,
          type: NotificationType.requestCashApproved,
          entityType: NotificationEntityType.cashRequest,
          entityId: 'RC-001',
          createdAt: createdAt,
          dedupKey: key,
          source: NotificationSource.event,
          read: true,
          amountEgp: 999,
        ),
      ),
      isTrue,
    );

    final publisher = FakeLocalNotificationPublisher();
    final coordinator = NotificationPresentationCoordinator(
      signedInDriverId: _me,
      publisher: publisher,
      visibility: () => NotificationPresentationVisibility.background,
    );
    final bridge = LedgerNotificationBridge(ledger, repository)..attach();
    addTearDown(() {
      bridge.detach();
      coordinator.dispose();
    });
    bridge.onStored = coordinator.present;

    final request = ledger.submitRequestCash(
      driverId: _me,
      amountEgp: 40,
      createdAt: DateTime(2026, 11, 21, 8),
    );
    expect(request.id, 'RC-001');
    ledger.approveCashRequest(
      request.id,
      processedAt: DateTime(2026, 11, 21, 9),
    );
    await bridge.idle;

    expect(publisher.shown, isEmpty);
    expect(publisher.replaced, isEmpty);
    final stored = (await repository.getNotifications(_me))
        .singleWhere((item) => item.dedupKey == key);
    expect(stored.type, NotificationType.requestCashApproved);
    expect(stored.read, isFalse);
    expect(stored.amountEgp, 40);
    expect(stored.createdAt, createdAt);
    expect(stored.id, key);
  });

  test('an add that is not stored does not notify presentation', () async {
    final ledger = MockCashLedger(senderBalanceEgp: 8000, maxLimitEgp: 20000);
    final repository = _DuplicateAddRepository();
    final bridge = LedgerNotificationBridge(ledger, repository)..attach();
    addTearDown(bridge.detach);
    var presented = 0;
    bridge.onStored = (_) async {
      presented += 1;
    };

    ledger.createPendingTransfer(
      senderId: _me,
      recipientId: 'DR-003',
      amountEgp: 100,
      createdAt: DateTime(2026, 11, 20, 9),
    );
    await bridge.idle;

    expect(repository.adds, greaterThan(0));
    expect(presented, 0);
  });

  testWidgets('resumed suppresses system notifications', (tester) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.resumed);
    await harness.approveSent(amountEgp: 100);

    expect(harness.publisher.shown, isEmpty);
    expect(
      await harness.typesInInbox(),
      contains(NotificationType.sentTransferApproved),
    );
  });

  testWidgets('inactive suppresses system notifications', (tester) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.inactive);
    await harness.approveSent(amountEgp: 100);

    expect(harness.publisher.shown, isEmpty);
    expect(
      await harness.typesInInbox(),
      contains(NotificationType.sentTransferApproved),
    );
  });

  testWidgets('paused permits eligible notifications', (tester) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.paused);
    await harness.approveSent(amountEgp: 100);

    expect(
      harness.publisher.shown.single.type,
      NotificationType.sentTransferApproved,
    );
    expect(harness.publisher.shown.single.driverId, _me);
  });

  testWidgets('hidden permits eligible notifications', (tester) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.hidden);
    await harness.approveSent(amountEgp: 120);

    expect(
      harness.publisher.shown.single.type,
      NotificationType.sentTransferApproved,
    );
  });

  testWidgets('detached suppresses notifications', (tester) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.detached);
    await harness.approveSent(amountEgp: 100);

    expect(harness.publisher.shown, isEmpty);
    expect(
      await harness.typesInInbox(),
      contains(NotificationType.sentTransferApproved),
    );
  });

  testWidgets('returning to resumed stops publishing', (tester) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.paused);
    await harness.approveSent(amountEgp: 100);
    expect(harness.publisher.shown, hasLength(1));

    await harness.lifecycle(AppLifecycleState.resumed);
    await harness.approveSent(amountEgp: 80);

    expect(harness.publisher.shown, hasLength(1));
    final approved = await harness.typesInInbox();
    expect(
      approved.where((type) => type == NotificationType.sentTransferApproved),
      hasLength(2),
    );
  });

  testWidgets('each allowlisted outcome publishes while backgrounded', (
    tester,
  ) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.paused);
    final at = DateTime(2026, 11, 20, 10);

    final approved = harness.ledger.createPendingTransfer(
      senderId: _me,
      recipientId: 'DR-003',
      amountEgp: 100,
      createdAt: at,
    );
    harness.ledger.approve(approved.id, finalizedAt: at);
    final rejected = harness.ledger.createPendingTransfer(
      senderId: _me,
      recipientId: 'DR-004',
      amountEgp: 80,
      createdAt: at,
    );
    harness.ledger.reject(rejected.id, finalizedAt: at);

    final request = harness.ledger.submitRequestCash(
      driverId: _me,
      amountEgp: 50,
      createdAt: at,
    );
    harness.ledger.approveCashRequest(request.id, processedAt: at);
    final requestDenied = harness.ledger.submitRequestCash(
      driverId: _me,
      amountEgp: 40,
      createdAt: at,
    );
    harness.ledger.rejectCashRequest(requestDenied.id, processedAt: at);

    final withdraw = harness.ledger.submitWithdraw(
      driverId: _me,
      amountEgp: 30,
      createdAt: at,
    );
    harness.ledger.approveCashRequest(withdraw.id, processedAt: at);
    final withdrawDenied = harness.ledger.submitWithdraw(
      driverId: _me,
      amountEgp: 20,
      createdAt: at,
    );
    harness.ledger.rejectCashRequest(withdrawDenied.id, processedAt: at);
    await harness.bridge.idle;

    expect(
      harness.publisher.shown.map((item) => item.type).toSet(),
      presentableNotificationTypes,
    );
    expect(harness.publisher.shown, hasLength(6));
    expect(harness.publisher.cancelAllCount, 0);
  });

  testWidgets('a non-allowlisted ledger event updates the inbox only', (
    tester,
  ) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.paused);
    harness.ledger.createPendingTransfer(
      senderId: _me,
      recipientId: 'DR-003',
      amountEgp: 100,
      createdAt: DateTime(2026, 11, 20, 11),
    );
    await harness.bridge.idle;

    expect(harness.publisher.shown, isEmpty);
    expect(
      await harness.typesInInbox(),
      contains(NotificationType.transferSent),
    );
  });

  testWidgets('seeded inbox records never publish', (tester) async {
    final publisher = FakeLocalNotificationPublisher();
    final repository = _repository(seed: true);
    final ledger = MockCashLedger(senderBalanceEgp: 8000, maxLimitEgp: 20000);
    final bridge = LedgerNotificationBridge(ledger, repository)..attach();
    addTearDown(bridge.detach);
    await _mount(tester, bridge: bridge, publisher: publisher, driverId: _me);

    final seeded = await repository.getNotifications(_me);
    expect(seeded, isNotEmpty);
    expect(
      seeded.every((item) => item.source == NotificationSource.seed),
      isTrue,
    );
    expect(publisher.shown, isEmpty);
  });

  testWidgets('inbox reload never publishes', (tester) async {
    final harness = await _pumpSession(tester, seed: true);
    final bloc = NotificationsBloc(
      driverId: _me,
      repository: harness.repository,
    );
    addTearDown(bloc.close);

    bloc.add(const NotificationsStarted());
    for (var i = 0; i < 6 && bloc.state.items.isEmpty; i++) {
      await tester.pump();
    }
    expect(bloc.state.items, isNotEmpty);

    bloc.add(const NotificationsRefreshed());
    for (var i = 0; i < 6 && bloc.state.loading; i++) {
      await tester.pump();
    }

    expect(bloc.state.items, isNotEmpty);
    expect(harness.publisher.shown, isEmpty);
    expect(harness.publisher.cancelAllCount, 0);
  });

  testWidgets('the same event is not published twice', (tester) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.paused);
    await harness.approveSent(amountEgp: 100);
    final posted = harness.publisher.shown.single;

    await harness.bridge.onStored?.call(posted);

    expect(harness.publisher.shown, hasLength(1));
  });

  testWidgets('an event for another driver never publishes', (tester) async {
    final harness = await _pumpSession(tester, driverId: 'DR-009');
    await harness.lifecycle(AppLifecycleState.paused);
    await harness.approveSent(amountEgp: 100);

    expect(harness.publisher.shown, isEmpty);
    final senderInbox = await harness.repository.getNotifications(_me);
    expect(
      senderInbox.map((item) => item.type),
      contains(NotificationType.sentTransferApproved),
    );
  });

  testWidgets('a new driver session cannot publish the previous driver event', (
    tester,
  ) async {
    final firstPublisher = FakeLocalNotificationPublisher();
    final ledger = MockCashLedger(senderBalanceEgp: 8000, maxLimitEgp: 20000);
    final repository = _repository();
    final bridge = LedgerNotificationBridge(ledger, repository)..attach();
    addTearDown(bridge.detach);
    await _mount(
      tester,
      bridge: bridge,
      publisher: firstPublisher,
      driverId: _me,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    final transfer = ledger.createPendingTransfer(
      senderId: _me,
      recipientId: 'DR-003',
      amountEgp: 100,
      createdAt: DateTime(2026, 11, 20, 12),
    );
    ledger.approve(transfer.id);
    await bridge.idle;
    final previous = firstPublisher.shown.single;

    final nextPublisher = FakeLocalNotificationPublisher();
    await _mount(
      tester,
      bridge: bridge,
      publisher: nextPublisher,
      driverId: 'DR-009',
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await bridge.onStored?.call(previous);

    expect(nextPublisher.shown, isEmpty);
    expect(firstPublisher.cancelAllCount, 0);
    expect(nextPublisher.cancelAllCount, 0);
  });

  testWidgets('disposing the session does not cancel tray notifications', (
    tester,
  ) async {
    final harness = await _pumpSession(tester);
    await harness.lifecycle(AppLifecycleState.paused);
    await harness.approveSent(amountEgp: 100);
    expect(harness.publisher.shown, hasLength(1));

    await tester.pumpWidget(const SizedBox());

    expect(harness.publisher.cancelAllCount, 0);
    expect(harness.publisher.shown, hasLength(1));
  });

  testWidgets('a publisher failure still keeps the inbox row', (tester) async {
    final harness = await _pumpSession(tester);
    harness.publisher.showError = StateError('tray unavailable');
    await harness.lifecycle(AppLifecycleState.paused);
    await harness.approveSent(amountEgp: 100);

    expect(harness.publisher.shown, isEmpty);
    expect(
      await harness.typesInInbox(),
      contains(NotificationType.sentTransferApproved),
    );
    expect(harness.publisher.cancelAllCount, 0);
  });

  testWidgets('permission denial does not break the inbox', (tester) async {
    final harness = await _pumpSession(tester);
    harness.publisher.permission = LocalNotificationPermission.denied;
    expect(
      await harness.publisher.requestPermission(),
      LocalNotificationPermission.denied,
    );

    await harness.lifecycle(AppLifecycleState.paused);
    await harness.approveSent(amountEgp: 100);

    expect(
      await harness.typesInInbox(),
      contains(NotificationType.sentTransferApproved),
    );
    expect(harness.publisher.permissionRequests, 1);
  });
}

NotificationRepositoryImpl _repository({bool seed = false}) {
  return NotificationRepositoryImpl(
    SharedPreferencesNotificationDataSource(),
    seedFor: seed ? MockNotificationSeed.forDriver : MockNotificationSeed.none,
  );
}

Future<_Harness> _pumpSession(
  WidgetTester tester, {
  bool seed = false,
  String driverId = _me,
}) async {
  final ledger = MockCashLedger(senderBalanceEgp: 8000, maxLimitEgp: 20000);
  final repository = _repository(seed: seed);
  final bridge = LedgerNotificationBridge(ledger, repository)..attach();
  final publisher = FakeLocalNotificationPublisher();
  addTearDown(bridge.detach);
  await _mount(
    tester,
    bridge: bridge,
    publisher: publisher,
    driverId: driverId,
  );
  return _Harness(
    tester: tester,
    ledger: ledger,
    repository: repository,
    bridge: bridge,
    publisher: publisher,
  );
}

Future<void> _mount(
  WidgetTester tester, {
  required LedgerNotificationBridge bridge,
  required FakeLocalNotificationPublisher publisher,
  required String driverId,
}) {
  return tester.pumpWidget(
    RepositoryProvider<LedgerNotificationBridge>.value(
      value: bridge,
      child: NotificationSession(
        driverId: driverId,
        publisher: publisher,
        child: const SizedBox(),
      ),
    ),
  );
}

class _Harness {
  final WidgetTester tester;
  final MockCashLedger ledger;
  final NotificationRepositoryImpl repository;
  final LedgerNotificationBridge bridge;
  final FakeLocalNotificationPublisher publisher;
  var _transfers = 0;

  _Harness({
    required this.tester,
    required this.ledger,
    required this.repository,
    required this.bridge,
    required this.publisher,
  });

  Future<void> lifecycle(AppLifecycleState state) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }

  Future<void> approveSent({required int amountEgp}) async {
    _transfers += 1;
    final transfer = ledger.createPendingTransfer(
      senderId: _me,
      recipientId: 'DR-003',
      amountEgp: amountEgp,
      createdAt: DateTime(2026, 11, 20, 9, _transfers),
    );
    ledger.approve(transfer.id);
    await bridge.idle;
  }

  Future<List<NotificationType>> typesInInbox() async {
    final items = await repository.getNotifications(_me);
    return [for (final item in items) item.type];
  }
}

/// Reports every add as a duplicate so presentation must stay quiet.
class _DuplicateAddRepository implements NotificationRepository {
  var adds = 0;

  @override
  Future<bool> add(AppNotification notification) async {
    adds += 1;
    return false;
  }

  @override
  Future<bool> update(AppNotification notification) async => false;

  @override
  Future<List<AppNotification>> getNotifications(String driverId) async =>
      const [];

  @override
  Future<void> markRead({required String driverId, required String id}) async {}

  @override
  Stream<String> get changes => const Stream.empty();
}
