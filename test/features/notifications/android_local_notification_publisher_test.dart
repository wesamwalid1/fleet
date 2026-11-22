import 'dart:async';

import 'package:driver_portal_app/core/localization/localized_string.dart';
import 'package:driver_portal_app/features/notifications/data/android_local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/data/android_notification_id.dart';
import 'package:driver_portal_app/features/notifications/domain/entities/app_notification.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the tray id is stable, positive, and distinct', () {
    const first = 'DR-001|cashRequest|RC-1';
    const second = 'DR-001|cashRequest|RC-2';
    const empty = '';

    expect(androidNotificationId(first), androidNotificationId(first));
    expect(androidNotificationId(empty), androidNotificationId(empty));
    expect(androidNotificationId(first), isNot(androidNotificationId(second)));
    expect(androidNotificationId(first), isNot(androidNotificationId(empty)));

    for (final value in [first, second, empty, 'a', 'approved']) {
      final id = androidNotificationId(value);
      expect(id, greaterThan(0));
      expect(id, lessThanOrEqualTo(0x7FFFFFFF));
    }
  });

  group('AndroidLocalNotificationPublisher', () {
    late _RecordingClient client;
    late AndroidLocalNotificationPublisher publisher;

    setUp(() {
      client = _RecordingClient();
      publisher = AndroidLocalNotificationPublisher(
        client: client,
        titleOf: (notification) => 'title:${notification.id}',
        bodyOf: (notification) => 'body:${notification.type.name}',
        isAndroid: () => true,
      );
    });

    AppNotification notice(String id) {
      return AppNotification(
        id: id,
        driverId: 'DR-001',
        type: NotificationType.requestCashApproved,
        entityType: NotificationEntityType.cashRequest,
        entityId: 'RC-1',
        createdAt: DateTime(2026, 11, 19, 12),
        dedupKey: id,
        source: NotificationSource.event,
        amountEgp: 200,
        counterpartyName: const LocalizedString(en: 'Khaled', ar: 'خالد'),
      );
    }

    test(
      'initialization creates the channel once and skips permission',
      () async {
        await publisher.initialize();
        await publisher.initialize();
        await Future.wait([publisher.initialize(), publisher.initialize()]);

        expect(client.initializations, 1);
        expect(client.icons, ['ic_notification']);
        expect(client.channels, [
          (
            id: AndroidLocalNotificationPublisher.channelId,
            name: 'Fleet',
            importance: AndroidLocalNotificationPublisher.high,
          ),
        ]);
        expect(client.notificationPermissionRequests, 0);
        expect(client.enabledChecks, 0);
      },
    );

    test('a failed initialization can be retried and then runs once', () async {
      client.initializationError = StateError('init');

      await expectLater(publisher.initialize(), throwsStateError);
      expect(client.initializations, 1);
      expect(client.completedInitializations, 0);
      expect(client.channels, isEmpty);

      await publisher.initialize();
      await publisher.initialize();
      await publisher.show(notice('DR-001|cashRequest|RC-1'));

      expect(client.initializations, 2);
      expect(client.completedInitializations, 1);
      expect(client.channels, hasLength(1));
      expect(client.shown, hasLength(1));
    });

    test(
      'concurrent initialization attempts share one in-flight call',
      () async {
        final hold = Completer<void>();
        client.holdInitialization = hold;
        final first = publisher.initialize();
        final second = publisher.initialize();
        await Future<void>.value();

        expect(client.initializations, 1);
        final observed = Future.wait([first, second]);
        hold.completeError(StateError('init'), StackTrace.empty);
        await expectLater(observed, throwsA(isA<StateError>()));

        final retry = Completer<void>();
        client.holdInitialization = retry;
        final third = publisher.initialize();
        final fourth = publisher.initialize();
        await Future<void>.value();

        expect(client.initializations, 2);
        retry.complete();
        await Future.wait([third, fourth]);
        await publisher.initialize();

        expect(client.initializations, 2);
        expect(client.completedInitializations, 1);
        expect(client.channels, hasLength(1));
      },
    );

    test('a custom channel name is used once', () async {
      final named = AndroidLocalNotificationPublisher(
        client: client,
        titleOf: (_) => 'title',
        bodyOf: (_) => 'body',
        channelName: 'تنبيهات فليت',
        isAndroid: () => true,
      );

      await named.initialize();

      expect(client.channels.single.name, 'تنبيهات فليت');
    });

    test('show posts the title, body, payload, and stable id', () async {
      final item = notice('DR-001|cashRequest|RC-1');

      await publisher.show(item);

      expect(client.shown, hasLength(1));
      final posted = client.shown.single;
      expect(posted.id, androidNotificationId(item.id));
      expect(posted.title, 'title:${item.id}');
      expect(posted.body, 'body:requestCashApproved');
      expect(posted.payload, item.id);
      expect(posted.channelId, 'fleet_outcomes');
      expect(posted.channelName, 'Fleet');
      expect(posted.icon, 'ic_notification');
      expect(posted.importance, 'high');
      expect(posted.priority, 'high');
      expect(client.initializations, 1);
      expect(client.notificationPermissionRequests, 0);
      expect(client.enabledChecks, 0);
    });

    test('replace uses the same tray id as show', () async {
      final item = notice('DR-001|cashRequest|RC-1');

      await publisher.show(item);
      await publisher.replace(
        item.copyWith(type: NotificationType.requestCashRejected),
      );

      expect(client.shown, hasLength(2));
      expect(client.shown.first.id, client.shown.last.id);
      expect(client.shown.last.payload, item.id);
      expect(client.shown.last.body, 'body:requestCashRejected');
      expect(client.initializations, 1);
    });

    test('cancel uses the mapped id and cancelAll runs once', () async {
      const id = 'DR-001|withdraw|W-9';

      await publisher.cancel(id);
      await publisher.cancelAll();

      expect(client.cancelled, [androidNotificationId(id)]);
      expect(client.cancelAllCount, 1);
    });

    test('API 33 and newer requests notification permission', () async {
      for (final sdk in [33, 36]) {
        client.notificationPermission = true;
        final current = _publisher(client, sdk: sdk);

        expect(
          await current.requestPermission(),
          LocalNotificationPermission.granted,
        );

        client.notificationPermission = false;
        expect(
          await current.requestPermission(),
          LocalNotificationPermission.denied,
        );

        client.notificationPermission = null;
        expect(
          await current.requestPermission(),
          LocalNotificationPermission.denied,
        );
      }

      expect(client.notificationPermissionRequests, 6);
      expect(client.enabledChecks, 0);
    });

    test('permission status reads enablement and does not request', () async {
      final current = _publisher(client, sdk: 33);

      client.enabled = true;
      expect(
        await current.permissionStatus(),
        LocalNotificationPermission.granted,
      );

      client.enabled = false;
      expect(
        await current.permissionStatus(),
        LocalNotificationPermission.denied,
      );

      client.enabled = null;
      await expectLater(current.permissionStatus(), throwsStateError);

      expect(client.enabledChecks, 3);
      expect(client.notificationPermissionRequests, 0);
      expect(client.initializations, 0);
    });

    test(
      'Android below API 33 reads whether notifications are enabled',
      () async {
        for (final sdk in [32, 24]) {
          client.enabled = true;
          final current = _publisher(client, sdk: sdk);

          expect(
            await current.requestPermission(),
            LocalNotificationPermission.granted,
          );

          client.enabled = false;
          expect(
            await current.requestPermission(),
            LocalNotificationPermission.denied,
          );

          client.enabled = null;
          expect(
            await current.requestPermission(),
            LocalNotificationPermission.denied,
          );
        }

        expect(client.enabledChecks, 6);
        expect(client.notificationPermissionRequests, 0);
      },
    );
  });

  test('non-Android calls do not touch the Android client', () async {
    final client = _RecordingClient();
    final publisher = AndroidLocalNotificationPublisher(
      client: client,
      titleOf: (_) => throw StateError('title'),
      bodyOf: (_) => throw StateError('body'),
      isAndroid: () => false,
      androidSdkInt: () => 33,
    );
    final item = AppNotification(
      id: 'DR-001|cashRequest|RC-1',
      driverId: 'DR-001',
      type: NotificationType.requestCashApproved,
      entityType: NotificationEntityType.cashRequest,
      entityId: 'RC-1',
      createdAt: DateTime(2026, 11, 19, 12),
      dedupKey: 'DR-001|cashRequest|RC-1',
      source: NotificationSource.event,
    );

    await publisher.initialize();
    await publisher.show(item);
    await publisher.replace(item);
    await publisher.cancel(item.id);
    await publisher.cancelAll();

    expect(
      await publisher.permissionStatus(),
      LocalNotificationPermission.granted,
    );
    expect(
      await publisher.requestPermission(),
      LocalNotificationPermission.granted,
    );
    expect(client.initializations, 0);
    expect(client.channels, isEmpty);
    expect(client.shown, isEmpty);
    expect(client.cancelled, isEmpty);
    expect(client.cancelAllCount, 0);
    expect(client.notificationPermissionRequests, 0);
    expect(client.enabledChecks, 0);
  });
}

AndroidLocalNotificationPublisher _publisher(
  _RecordingClient client, {
  required int sdk,
}) {
  return AndroidLocalNotificationPublisher(
    client: client,
    titleOf: (_) => 'title',
    bodyOf: (_) => 'body',
    isAndroid: () => true,
    androidSdkInt: () => sdk,
  );
}

class _RecordingClient implements AndroidNotificationClient {
  var initializations = 0;
  var completedInitializations = 0;
  Completer<void>? holdInitialization;
  Object? initializationError;
  var notificationPermissionRequests = 0;
  var enabledChecks = 0;
  var cancelAllCount = 0;
  bool? notificationPermission = true;
  bool? enabled = true;
  final icons = <String>[];
  final channels = <({String id, String name, String importance})>[];
  final shown = <_Posted>[];
  final cancelled = <int>[];

  @override
  Future<void> initialize({required String icon}) async {
    initializations += 1;
    icons.add(icon);
    final hold = holdInitialization;
    if (hold != null) {
      holdInitialization = null;
      await hold.future;
    }
    final error = initializationError;
    if (error != null) {
      initializationError = null;
      throw error;
    }
    completedInitializations += 1;
  }

  @override
  Future<void> createChannel({
    required String id,
    required String name,
    required String importance,
  }) async {
    channels.add((id: id, name: name, importance: importance));
  }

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
    shown.add(
      _Posted(
        id: id,
        title: title,
        body: body,
        payload: payload,
        channelId: channelId,
        channelName: channelName,
        icon: icon,
        importance: importance,
        priority: priority,
      ),
    );
  }

  @override
  Future<void> cancel({required int id}) async {
    cancelled.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount += 1;
  }

  @override
  Future<bool?> requestNotificationsPermission() async {
    notificationPermissionRequests += 1;
    return notificationPermission;
  }

  @override
  Future<bool?> areNotificationsEnabled() async {
    enabledChecks += 1;
    return enabled;
  }
}

class _Posted {
  final int id;
  final String title;
  final String body;
  final String payload;
  final String channelId;
  final String channelName;
  final String icon;
  final String importance;
  final String priority;

  const _Posted({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
    required this.channelId,
    required this.channelName,
    required this.icon,
    required this.importance,
    required this.priority,
  });
}
