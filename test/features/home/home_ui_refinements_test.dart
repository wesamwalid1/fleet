import 'package:driver_portal_app/core/session/home_scope.dart';
import 'package:driver_portal_app/core/theme/app_colors.dart';
import 'package:driver_portal_app/core/theme/app_surfaces.dart';
import 'package:driver_portal_app/core/theme/app_theme.dart';
import 'package:driver_portal_app/core/widgets/text_link.dart';
import 'package:driver_portal_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_connectivity.dart';
import '../../support/reveal_finance.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    final mode = theme.brightness == Brightness.dark ? 'dark' : 'light';

    testWidgets('Active Trip bus icons use AppPalette.action in $mode', (
      tester,
    ) async {
      late Color expected;
      await _pump(tester, theme: theme, onBuild: (context) {
        expected = AppPalette.of(context).action;
      });

      final filters = tester.widgetList<ColorFiltered>(
        find.descendant(
          of: find.byKey(const Key('home-trip-arrow')),
          matching: find.byType(ColorFiltered),
        ),
      );
      expect(filters, isNotEmpty);
      expect(
        filters.first.colorFilter,
        ColorFilter.mode(expected, BlendMode.srcIn),
      );
      expect(expected, isNot(AppColors.primary));
      expect(expected, isNot(AppColors.pink));
    });

    testWidgets('Home section TextLinks use AppPalette.action in $mode', (
      tester,
    ) async {
      late Color expected;
      await _pump(tester, theme: theme, onBuild: (context) {
        expected = AppPalette.of(context).action;
      });

      for (final key in const [
        'home-view-all-approvals',
        'home-recent-see-all',
      ]) {
        final link = find.byKey(Key(key));
        expect(link, findsOneWidget);
        expect(tester.widget(link), isA<TextLink>());
        final button = tester.widget<TextButton>(
          find.descendant(of: link, matching: find.byType(TextButton)),
        );
        expect(button.style?.foregroundColor?.resolve({}), expected);
        expect(
          find.descendant(of: link, matching: find.byIcon(Icons.chevron_right)),
          findsOneWidget,
        );
      }
      expect(expected, isNot(AppColors.primary));
    });
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required ThemeData theme,
  void Function(BuildContext context)? onBuild,
}) async {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    withConnectivity(
      child: MaterialApp(
        theme: theme,
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          onBuild?.call(context);
          return child!;
        },
        home: HomeScope(now: () => DateTime(2026, 10, 20, 9)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await revealHomeFinance(tester);
}
