import 'package:driver_portal_app/core/routing/app_router.dart';
import 'package:driver_portal_app/core/widgets/app_sheet.dart';
import 'package:driver_portal_app/features/auth/domain/entities/user.dart';
import 'package:driver_portal_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:driver_portal_app/features/auth/domain/usecases/logout_use_case.dart';
import 'package:driver_portal_app/features/notifications/data/notification_permission_prompt_store.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_permission_prompt.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_permission_session.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_intents.dart';
import 'package:driver_portal_app/features/profile/presentation/logout_dialog.dart';
import 'package:driver_portal_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_notification_presentation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the request flag survives a successful logout', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPreferencesNotificationPermissionPromptStore();
    await store.markRequestInitiated();
    final publisher = FakeLocalNotificationPublisher();

    await tester.pumpWidget(
      RepositoryProvider<LogoutUseCase>(
        create: (_) => LogoutUseCase(_Auth(() async {})),
        child: RepositoryProvider<LocalNotificationPublisher>.value(
          value: publisher,
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            onGenerateRoute: (settings) {
              if (settings.name == AppRoute.login) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (_) => const Text('signed-out'),
                );
              }
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const SizedBox(),
              );
            },
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showLogoutDialog(context),
                  child: const Text('out'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('out'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logout-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('signed-out'), findsOneWidget);
    expect(publisher.cancelAllCount, 1);
    expect(await store.wasRequestInitiated(), isTrue);
  });

  test('a preference failure is reported by the store', () async {
    final store = SharedPreferencesNotificationPermissionPromptStore(
      preferences: () async => throw StateError('disk'),
    );

    await expectLater(store.wasRequestInitiated(), throwsStateError);
    await expectLater(store.markRequestInitiated(), throwsStateError);
  });

  testWidgets('SDK below 33 skips the explanation', (tester) async {
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.denied;
    final store = _MemoryStore();

    await _pump(tester, publisher: publisher, store: store, sdk: 32);

    expect(find.text('Allow notifications.'), findsNothing);
    expect(publisher.statusReads, 0);
    expect(publisher.permissionRequests, 0);
    expect(store.initiated, isFalse);
  });

  testWidgets('an already granted permission shows nothing', (tester) async {
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.granted;
    final store = _MemoryStore();

    await _pump(tester, publisher: publisher, store: store, sdk: 33);

    expect(find.text('Allow notifications.'), findsNothing);
    expect(publisher.statusReads, 1);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets('a missing flag shows the explanation without requesting', (
    tester,
  ) async {
    final harness = await _show(tester);

    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(find.text('home'), findsOneWidget);
    expect(harness.publisher.permissionRequests, 0);
    expect(harness.store.initiated, isFalse);
  });

  testWidgets('Not now does not record a request', (tester) async {
    await _expectDismissed(tester, _notNow);
  });

  testWidgets('the barrier does not record a request', (tester) async {
    await _expectDismissed(tester, _barrier);
  });

  testWidgets('dragging the sheet does not record a request', (tester) async {
    await _expectDismissed(tester, _drag);
  });

  testWidgets('system back does not record a request', (tester) async {
    await _expectDismissed(tester, _back);
  });

  testWidgets('dismissal stays quiet for remounts in the same session', (
    tester,
  ) async {
    final session = NotificationPermissionPromptSession();
    final first = await _show(tester, session: session);
    await _notNow(tester);
    await tester.pumpWidget(const SizedBox());

    await _pump(
      tester,
      publisher: first.publisher,
      store: first.store,
      sdk: 33,
      session: session,
    );

    expect(find.text('Allow notifications.'), findsNothing);
    expect(first.publisher.permissionRequests, 0);
  });

  testWidgets('a new session can explain again after dismissal', (
    tester,
  ) async {
    final store = _MemoryStore();
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.denied;
    final first = NotificationPermissionPromptSession();
    await _show(tester, publisher: publisher, store: store, session: first);
    await _notNow(tester);
    await tester.pumpWidget(const SizedBox());

    await _show(
      tester,
      publisher: publisher,
      store: store,
      session: NotificationPermissionPromptSession(),
    );

    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets('the signed-in scope keeps a dismissal across host remounts', (
    tester,
  ) async {
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.denied;
    final store = _MemoryStore();

    await _pumpOwned(tester, publisher: publisher, store: store, host: 'a');
    expect(find.text('Allow notifications.'), findsOneWidget);
    await _notNow(tester);

    await _pumpOwned(tester, publisher: publisher, store: store, host: 'b');

    expect(find.text('Allow notifications.'), findsNothing);
    expect(store.initiated, isFalse);
    expect(store.writes, 0);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets('a new signed-in scope can explain after a dismissal', (
    tester,
  ) async {
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.denied;
    final store = _MemoryStore();
    await _pumpOwned(tester, publisher: publisher, store: store, host: 'a');
    await _notNow(tester);
    await tester.pumpWidget(const SizedBox());

    await _pumpOwned(tester, publisher: publisher, store: store, host: 'a');

    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(store.initiated, isFalse);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets('Continue records the flag before one granted request', (
    tester,
  ) async {
    final harness = await _show(tester);
    harness.publisher.permission = LocalNotificationPermission.granted;
    harness.store.onWrite = () {
      expect(harness.publisher.permissionRequests, 0);
    };

    await tester.tap(find.byKey(const Key('notification-permission-continue')));
    await tester.pumpAndSettle();

    expect(harness.store.initiated, isTrue);
    expect(harness.publisher.permissionRequests, 1);
    expect(find.text('home'), findsOneWidget);
    expect(find.text('inbox'), findsOneWidget);
    expect(find.text('Allow notifications.'), findsNothing);
  });

  testWidgets('a denied request leaves Home in place', (tester) async {
    final harness = await _show(tester);
    harness.publisher.permission = LocalNotificationPermission.denied;

    await tester.tap(find.byKey(const Key('notification-permission-continue')));
    await tester.pumpAndSettle();

    expect(harness.store.initiated, isTrue);
    expect(harness.publisher.permissionRequests, 1);
    expect(find.text('home'), findsOneWidget);
    expect(find.text('inbox'), findsOneWidget);
  });

  testWidgets('an existing flag does not ask again', (tester) async {
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.denied;
    final store = _MemoryStore()..initiated = true;

    await _pump(
      tester,
      publisher: publisher,
      store: store,
      sdk: 33,
      session: NotificationPermissionPromptSession(),
    );

    expect(find.text('Allow notifications.'), findsNothing);
    expect(publisher.permissionRequests, 0);
    expect(store.writes, 0);
  });

  testWidgets('an unreadable status does not show or save', (tester) async {
    final publisher = FakeLocalNotificationPublisher()
      ..statusError = StateError('unknown');
    final store = _MemoryStore();

    await _pump(tester, publisher: publisher, store: store, sdk: 33);

    expect(find.text('Allow notifications.'), findsNothing);
    expect(store.writes, 0);
    expect(publisher.permissionRequests, 0);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('an unreadable preference does not show or request', (
    tester,
  ) async {
    final store = _MemoryStore()..failRead = true;

    await _pump(
      tester,
      publisher: FakeLocalNotificationPublisher()
        ..status = LocalNotificationPermission.denied,
      store: store,
      sdk: 33,
    );

    expect(find.text('Allow notifications.'), findsNothing);
    expect(store.writes, 0);
  });

  testWidgets('a failed save does not request permission', (tester) async {
    final harness = await _show(tester)
      ..store.failWrite = true;

    await tester.tap(find.byKey(const Key('notification-permission-continue')));
    await tester.pumpAndSettle();

    expect(harness.store.initiated, isFalse);
    expect(harness.publisher.permissionRequests, 0);
    expect(find.text('home'), findsOneWidget);
    expect(find.text('inbox'), findsOneWidget);
  });

  testWidgets('a failed permission request keeps the flag and Home', (
    tester,
  ) async {
    final harness = await _show(tester);
    harness.publisher.permissionError = StateError('prompt');

    await tester.tap(find.byKey(const Key('notification-permission-continue')));
    await tester.pumpAndSettle();

    expect(harness.store.initiated, isTrue);
    expect(harness.publisher.permissionRequests, 1);
    expect(find.text('home'), findsOneWidget);
    expect(find.text('inbox'), findsOneWidget);
  });

  testWidgets('Arabic explains from the right', (tester) async {
    await _show(tester, locale: const Locale('ar'));

    expect(find.text('السماح بالإشعارات'), findsOneWidget);
    expect(
      find.text(
        'يمكن لفليت إشعارك عند الموافقة على طلب نقد أو سحب أو تحويل، أو رفض أيٍّ منها.',
      ),
      findsOneWidget,
    );
    expect(find.text('متابعة'), findsOneWidget);
    expect(find.text('ليس الآن'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('السماح بالإشعارات'))),
      TextDirection.rtl,
    );
  });

  testWidgets('a pending notification tap defers the explanation', (
    tester,
  ) async {
    final intents = NotificationTapIntents()..submit('note-1');
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.denied;

    await _pump(
      tester,
      publisher: publisher,
      store: _MemoryStore(),
      sdk: 33,
      taps: intents,
    );

    expect(find.text('Allow notifications.'), findsNothing);
    expect(publisher.statusReads, 0);

    final claim = intents.claim()!;
    intents.complete(claim.id, claim.generation);
    await tester.pumpAndSettle();

    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(publisher.permissionRequests, 0);
  });

  testWidgets('the explanation waits until the shell route is current', (
    tester,
  ) async {
    final intents = NotificationTapIntents()..submit('note-1');
    final publisher = FakeLocalNotificationPublisher()
      ..status = LocalNotificationPermission.denied;
    await _pump(
      tester,
      publisher: publisher,
      store: _MemoryStore(),
      sdk: 33,
      taps: intents,
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Text('details')),
    );
    await tester.pumpAndSettle();
    final claim = intents.claim()!;
    intents.complete(claim.id, claim.generation);
    await tester.pump();

    expect(find.text('details'), findsOneWidget);
    expect(find.text('Allow notifications.'), findsNothing);

    navigator.pop();
    await tester.pumpAndSettle();

    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(publisher.permissionRequests, 0);
  });
}

class _Harness {
  final FakeLocalNotificationPublisher publisher;
  final _MemoryStore store;
  final NotificationPermissionPromptSession session;

  _Harness(this.publisher, this.store, this.session);
}

Future<_Harness> _show(
  WidgetTester tester, {
  FakeLocalNotificationPublisher? publisher,
  _MemoryStore? store,
  NotificationPermissionPromptSession? session,
  Locale locale = const Locale('en'),
}) async {
  final resolvedPublisher =
      publisher ??
      (FakeLocalNotificationPublisher()
        ..status = LocalNotificationPermission.denied);
  final resolvedStore = store ?? _MemoryStore();
  final resolvedSession = session ?? NotificationPermissionPromptSession();
  await _pump(
    tester,
    publisher: resolvedPublisher,
    store: resolvedStore,
    sdk: 33,
    session: resolvedSession,
    locale: locale,
  );
  return _Harness(resolvedPublisher, resolvedStore, resolvedSession);
}

Future<void> _pumpOwned(
  WidgetTester tester, {
  required FakeLocalNotificationPublisher publisher,
  required _MemoryStore store,
  required String host,
}) {
  return _pump(
    tester,
    publisher: publisher,
    store: store,
    sdk: 33,
    home: NotificationPermissionAnchor(
      child: NotificationPermissionPromptHost(
        key: ValueKey(host),
        publisher: publisher,
        store: store,
        sdkInt: () => 33,
        child: const Column(children: [Text('home'), Text('inbox')]),
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required FakeLocalNotificationPublisher publisher,
  required _MemoryStore store,
  required int sdk,
  NotificationPermissionPromptSession? session,
  NotificationTapIntents? taps,
  Locale locale = const Locale('en'),
  Widget? home,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home:
          home ??
          NotificationPermissionPrompt(
            publisher: publisher,
            store: store,
            session: session ?? NotificationPermissionPromptSession(),
            sdkInt: () => sdk,
            taps: taps,
            child: const Column(children: [Text('home'), Text('inbox')]),
          ),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pumpAndSettle();
}

Future<void> _expectDismissed(
  WidgetTester tester,
  Future<void> Function(WidgetTester tester) dismiss,
) async {
  final harness = await _show(tester);
  await dismiss(tester);

  expect(find.text('Allow notifications.'), findsNothing);
  expect(find.text('home'), findsOneWidget);
  expect(harness.store.initiated, isFalse);
  expect(harness.publisher.permissionRequests, 0);
  expect(harness.session.quiet, isTrue);
}

Future<void> _notNow(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('notification-permission-not-now')));
  await tester.pumpAndSettle();
}

Future<void> _barrier(WidgetTester tester) async {
  await tester.tap(find.byType(ModalBarrier).last);
  await tester.pumpAndSettle();
}

Future<void> _drag(WidgetTester tester) async {
  final handle = tester.getTopLeft(find.byType(SheetHandle));
  await tester.dragFrom(handle + const Offset(20, 2), const Offset(0, 500));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

class _MemoryStore implements NotificationPermissionPromptStore {
  var initiated = false;
  var failRead = false;
  var failWrite = false;
  var writes = 0;
  void Function()? onWrite;

  @override
  Future<bool> wasRequestInitiated() async {
    if (failRead) throw StateError('read');
    return initiated;
  }

  @override
  Future<void> markRequestInitiated() async {
    writes += 1;
    onWrite?.call();
    if (failWrite) throw StateError('write');
    initiated = true;
  }
}

class _Auth implements AuthRepository {
  final Future<void> Function() _logout;

  _Auth(this._logout);

  @override
  Future<User> login({required String email, required String password}) {
    throw UnimplementedError();
  }

  @override
  Future<void> logout() => _logout();

  @override
  Future<User?> restoreSession() async => null;
}
