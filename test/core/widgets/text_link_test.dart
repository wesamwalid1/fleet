import 'package:driver_portal_app/core/theme/app_colors.dart';
import 'package:driver_portal_app/core/theme/app_surfaces.dart';
import 'package:driver_portal_app/core/theme/app_theme.dart';
import 'package:driver_portal_app/core/widgets/text_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('forwardChevron', () {
    for (final locale in const [Locale('en'), Locale('ar')]) {
      testWidgets('points right in $locale', (tester) async {
        late IconData icon;
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) {
                icon = forwardChevron(context);
                return const SizedBox();
              },
            ),
          ),
        );
        expect(icon, Icons.chevron_right);
      });
    }
  });

  for (final theme in [AppTheme.light, AppTheme.dark]) {
    final mode = theme.brightness == Brightness.dark ? 'dark' : 'light';

    testWidgets('TextLink uses AppPalette.action in $mode', (tester) async {
      late Color expected;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              expected = AppPalette.of(context).action;
              return Scaffold(
                body: TextLink(
                  key: const Key('sample-link'),
                  label: 'View all',
                  onPressed: () {},
                ),
              );
            },
          ),
        ),
      );

      final button = tester.widget<TextButton>(
        find.descendant(
          of: find.byKey(const Key('sample-link')),
          matching: find.byType(TextButton),
        ),
      );
      expect(button.style?.foregroundColor?.resolve({}), expected);
      expect(expected, isNot(AppColors.primary));

      final chevron = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('sample-link')),
          matching: find.byIcon(Icons.chevron_right),
        ),
      );
      expect(chevron.icon, Icons.chevron_right);
    });
  }
}
