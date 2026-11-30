import 'package:driver_portal_app/core/connectivity/domain/network_status.dart';
import 'package:driver_portal_app/core/connectivity/presentation/widgets/offline_banner.dart';
import 'package:driver_portal_app/core/connectivity/presentation/widgets/offline_retry_button.dart';
import 'package:driver_portal_app/core/connectivity/presentation/widgets/offline_unavailable.dart';
import 'package:driver_portal_app/core/theme/app_colors.dart';
import 'package:driver_portal_app/core/theme/app_surfaces.dart';
import 'package:driver_portal_app/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppPalette offline tokens', () {
    test('constants match the approved Offline Retry pairing', () {
      expect(AppColors.ink900, const Color(0xFF1E263B));
      expect(AppColors.accent, const Color(0xFFF59E0B));
    });

    testWidgets('ink and accent resolve the same in Light and Dark', (
      tester,
    ) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Builder(
              builder: (context) {
                final palette = AppPalette.of(context);
                expect(palette.ink, AppColors.ink900);
                expect(palette.accent, AppColors.accent);
                return const SizedBox();
              },
            ),
          ),
        );
      }
    });
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    group('OfflineBanner ($mode)', () {
      testWidgets('hides when online', (tester) async {
        await _pump(
          tester,
          mode: mode,
          child: OfflineBanner(
            status: NetworkStatus.online,
            title: 'Offline',
            hint: 'Hint',
            retryLabel: 'Retry',
            onRetry: () {},
          ),
        );
        expect(find.byKey(const Key('offline-banner')), findsNothing);
      });

      testWidgets('shows for offline and uses Fleet colors', (tester) async {
        var retries = 0;
        await _pump(
          tester,
          mode: mode,
          child: OfflineBanner(
            status: NetworkStatus.offline,
            title: 'Offline',
            hint: 'Hint',
            retryLabel: 'Retry',
            onRetry: () => retries++,
          ),
        );

        final banner = find.byKey(const Key('offline-banner'));
        expect(banner, findsOneWidget);

        final material = tester.widget<Material>(banner);
        final context = tester.element(banner);
        final palette = AppPalette.of(context);
        expect(material.color, palette.surface);
        expect(material.color, isNot(AppColors.warningBackground));

        final button = tester.widget<FilledButton>(
          find.byKey(const Key('offline-banner-retry')),
        );
        expect(button.style?.backgroundColor?.resolve({}), AppColors.ink900);
        expect(
          button.style?.foregroundColor?.resolve({}),
          const Color(0xFFF59E0B),
        );
        expect(
          button.style?.backgroundColor?.resolve({}),
          isNot(AppColors.primary),
        );

        await tester.tap(find.byKey(const Key('offline-banner-retry')));
        expect(retries, 1);
      });

      testWidgets('shows progress while retrying', (tester) async {
        await _pump(
          tester,
          mode: mode,
          child: OfflineBanner(
            status: NetworkStatus.unreachable,
            title: 'Offline',
            hint: 'Hint',
            retryLabel: 'Retry',
            retrying: true,
            onRetry: () {},
          ),
        );

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        final progress = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(progress.color, const Color(0xFFF59E0B));
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('offline-banner-retry')))
              .onPressed,
          isNull,
        );
      });
    });

    group('OfflineUnavailable ($mode)', () {
      testWidgets('uses Fleet surface colors and shared Retry', (tester) async {
        var retries = 0;
        await _pump(
          tester,
          mode: mode,
          child: OfflineUnavailable(
            title: 'Unavailable',
            hint: 'Hint',
            retryLabel: 'Retry',
            onRetry: () => retries++,
          ),
        );

        expect(find.byKey(const Key('offline-unavailable')), findsOneWidget);
        expect(find.byType(OfflineRetryButton), findsOneWidget);

        final button = tester.widget<FilledButton>(
          find.byKey(const Key('offline-unavailable-retry')),
        );
        expect(button.style?.backgroundColor?.resolve({}), AppColors.ink900);
        expect(
          button.style?.foregroundColor?.resolve({}),
          const Color(0xFFF59E0B),
        );
        expect(
          button.style?.backgroundColor?.resolve({}),
          isNot(AppColors.primary),
        );

        final icon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const Key('offline-unavailable')),
            matching: find.byIcon(Icons.cloud_off_outlined),
          ),
        );
        final context = tester.element(
          find.byKey(const Key('offline-unavailable')),
        );
        expect(icon.color, AppPalette.of(context).muted);
        expect(icon.color, isNot(AppColors.warningText));

        await tester.tap(find.byKey(const Key('offline-unavailable-retry')));
        expect(retries, 1);
      });

      testWidgets('shows accent progress while retrying', (tester) async {
        await _pump(
          tester,
          mode: mode,
          child: OfflineUnavailable(
            title: 'Unavailable',
            hint: 'Hint',
            retryLabel: 'Retry',
            retrying: true,
            onRetry: () {},
          ),
        );

        final progress = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(progress.color, const Color(0xFFF59E0B));
        expect(progress.color, isNot(Colors.white));
      });
    });
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required ThemeMode mode,
  required Widget child,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: mode == ThemeMode.dark ? AppTheme.dark : AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}
