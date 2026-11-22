import 'package:driver_portal_app/features/notifications/data/android_local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/data/notification_tap_source.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_intents.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a warm selection emits the original payload', () {
    final intents = NotificationTapIntents();
    final source = _source(intents);

    source.onResponse(
      const NotificationTapEvent(payload: 'note-1', selected: true),
    );

    expect(intents.pending, 'note-1');
  });

  test('null and empty payloads are ignored', () {
    final intents = NotificationTapIntents();
    final source = _source(intents);

    source.onResponse(const NotificationTapEvent(selected: true));
    source.onResponse(const NotificationTapEvent(payload: '', selected: true));
    source.onResponse(
      const NotificationTapEvent(payload: '   ', selected: true),
    );

    expect(intents.pending, isNull);
  });

  test('a non-selection response is ignored', () {
    final intents = NotificationTapIntents();
    final source = _source(intents);

    source.onResponse(
      const NotificationTapEvent(payload: 'note-1', selected: false),
    );

    expect(intents.pending, isNull);
  });

  test(
    'cold launch details emit only when the notification launched the app',
    () async {
      final intents = NotificationTapIntents();
      final reads = <NotificationTapEvent?>[
        const NotificationTapEvent(
          payload: 'note-1',
          selected: true,
          launched: false,
        ),
      ];
      final source = NotificationTapSource(
        submit: intents.submit,
        readLaunchDetails: () async => reads.removeAt(0),
      );

      await source.captureColdStart();
      expect(intents.pending, isNull);

      final launched = NotificationTapIntents();
      final launchedSource = NotificationTapSource(
        submit: launched.submit,
        readLaunchDetails: () async => const NotificationTapEvent(
          payload: 'note-9',
          selected: true,
          launched: true,
        ),
      );
      await launchedSource.captureColdStart();
      expect(launched.pending, 'note-9');
    },
  );

  test('the cold payload is read once', () async {
    var reads = 0;
    final intents = NotificationTapIntents();
    final source = NotificationTapSource(
      submit: intents.submit,
      readLaunchDetails: () async {
        reads += 1;
        return const NotificationTapEvent(
          payload: 'note-1',
          selected: true,
          launched: true,
        );
      },
    );

    await source.captureColdStart();
    await source.captureColdStart();

    expect(reads, 1);
    expect(intents.pending, 'note-1');
  });

  test('launch-detail and initialization failures do not escape', () async {
    final intents = NotificationTapIntents();
    final source = NotificationTapSource(
      submit: intents.submit,
      readLaunchDetails: () async => throw StateError('plugin'),
    );

    await expectLater(source.captureColdStart(), completes);
    expect(intents.pending, isNull);

    var captured = false;
    await expectLater(
      startAppNotifications(
        initialize: () async => throw StateError('init'),
        captureColdStart: () async {
          captured = true;
        },
      ),
      completes,
    );
    expect(captured, isTrue);
  });

  test(
    'cold launch details are read once despite initialization retries',
    () async {
      var reads = 0;
      final client = _OnceFailingClient();
      final publisher = AndroidLocalNotificationPublisher(
        client: client,
        titleOf: (_) => 'title',
        bodyOf: (_) => 'body',
        isAndroid: () => true,
      );
      final source = NotificationTapSource(
        submit: (_) {},
        readLaunchDetails: () async {
          reads += 1;
          return const NotificationTapEvent(
            payload: 'note-1',
            selected: true,
            launched: true,
          );
        },
      );

      await startAppNotifications(
        initialize: publisher.initialize,
        captureColdStart: source.captureColdStart,
      );
      await publisher.initialize();
      await publisher.initialize();
      await source.captureColdStart();

      expect(reads, 1);
      expect(client.attempts, 2);
      expect(client.registrations, 1);
    },
  );
}

class _OnceFailingClient implements AndroidNotificationClient {
  var attempts = 0;
  var registrations = 0;

  @override
  Future<void> initialize({required String icon}) async {
    attempts += 1;
    if (attempts == 1) throw StateError('init');
    registrations += 1;
  }

  @override
  Future<void> createChannel({
    required String id,
    required String name,
    required String importance,
  }) async {}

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
  }) async {}

  @override
  Future<void> cancel({required int id}) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<bool?> requestNotificationsPermission() async => true;

  @override
  Future<bool?> areNotificationsEnabled() async => true;
}

NotificationTapSource _source(NotificationTapIntents intents) {
  return NotificationTapSource(
    submit: intents.submit,
    readLaunchDetails: () async => null,
  );
}
