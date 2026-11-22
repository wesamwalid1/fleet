import 'package:driver_portal_app/core/routing/app_router.dart';
import 'package:driver_portal_app/features/auth/domain/entities/user.dart';
import 'package:driver_portal_app/features/auth/domain/failures/auth_failure.dart';
import 'package:driver_portal_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:driver_portal_app/features/auth/domain/usecases/logout_use_case.dart';
import 'package:driver_portal_app/features/notifications/domain/local_notification_publisher.dart';
import 'package:driver_portal_app/features/notifications/presentation/notification_tap_intents.dart';
import 'package:driver_portal_app/features/profile/presentation/logout_dialog.dart';
import 'package:driver_portal_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_notification_presentation.dart';

void main() {
  testWidgets('successful logout cancels tray notifications once', (
    tester,
  ) async {
    final publisher = FakeLocalNotificationPublisher();
    final intents = NotificationTapIntents()..submit('note-1');
    await _pump(
      tester,
      auth: _Auth(() async {}),
      publisher: publisher,
      intents: intents,
    );

    await _confirm(tester);

    expect(publisher.cancelAllCount, 1);
    expect(intents.pending, isNull);
    expect(find.text('signed-out'), findsOneWidget);
  });

  testWidgets('a tray failure still leaves the signed-out route', (
    tester,
  ) async {
    final publisher = FakeLocalNotificationPublisher()
      ..cancelAllError = StateError('tray unavailable');
    await _pump(tester, auth: _Auth(() async {}), publisher: publisher);

    await _confirm(tester);

    expect(publisher.cancelAllCount, 1);
    expect(find.text('signed-out'), findsOneWidget);
  });

  testWidgets('failed logout does not cancel tray notifications', (
    tester,
  ) async {
    final publisher = FakeLocalNotificationPublisher();
    final intents = NotificationTapIntents()..submit('note-1');
    await _pump(
      tester,
      auth: _Auth(() async => throw const LogoutFailure()),
      publisher: publisher,
      intents: intents,
    );

    await _confirm(tester);

    expect(publisher.cancelAllCount, 0);
    expect(intents.pending, 'note-1');
    expect(find.byKey(const Key('logout-failed')), findsOneWidget);
    expect(find.text('signed-out'), findsNothing);
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required AuthRepository auth,
  required LocalNotificationPublisher publisher,
  NotificationTapIntents? intents,
}) {
  return tester.pumpWidget(
    RepositoryProvider<LogoutUseCase>(
      create: (_) => LogoutUseCase(auth),
      child: RepositoryProvider<LocalNotificationPublisher>.value(
        value: publisher,
        child: RepositoryProvider<NotificationTapIntents>.value(
          value: intents ?? NotificationTapIntents(),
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
    ),
  );
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.text('out'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('logout-confirm')));
  await tester.pumpAndSettle();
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
