import 'dart:typed_data';

import 'package:driver_portal_app/core/session/home_scope.dart';
import 'package:driver_portal_app/core/theme/app_colors.dart';
import 'package:driver_portal_app/core/theme/app_theme.dart';
import 'package:driver_portal_app/features/driver_photo/presentation/driver_mark.dart';
import 'package:driver_portal_app/features/driver_photo/presentation/driver_photo_crop_page.dart';
import 'package:driver_portal_app/features/driver_photo/presentation/driver_photo_sheet.dart';
import 'package:driver_portal_app/features/driver_photo/presentation/driver_photo_viewer.dart';
import 'package:driver_portal_app/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_driver_photo.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugDriverPhotoCropOverride = null;
  });

  tearDown(() {
    debugDriverPhotoCropOverride = null;
  });

  testWidgets('profile and home show initials when no photo exists', (
    tester,
  ) async {
    await _pumpApp(tester, FakeDriverPhotoRepository());
    expect(find.byKey(const Key('home-avatar')), findsOneWidget);
    expect(find.text('AA'), findsWidgets);

    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-avatar')), findsOneWidget);
    expect(
      find.descendant(of: find.byType(DriverMark), matching: find.text('AA')),
      findsWidgets,
    );
  });

  testWidgets('saved photo appears on home and profile', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo);
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsWidgets);

    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-avatar')), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('profile opens the photo sheet with gallery and camera', (
    tester,
  ) async {
    await _pumpApp(tester, FakeDriverPhotoRepository());
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-photo-take')), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-gallery')), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-view')), findsNothing);
    expect(find.byKey(const Key('profile-photo-remove')), findsNothing);
    expect(find.text('Take photo'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
  });

  testWidgets('view and remove appear only when a photo exists', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-photo-view')), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-remove')), findsOneWidget);
    expect(find.text('View current photo'), findsOneWidget);
    expect(find.text('Remove photo'), findsOneWidget);
  });

  testWidgets('home avatar opens profile and does not open the photo sheet', (
    tester,
  ) async {
    await _pumpApp(tester, FakeDriverPhotoRepository());
    await tester.tap(find.byKey(const Key('home-avatar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-header')), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-take')), findsNothing);
  });

  testWidgets('long press opens viewer when a photo exists', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    expect(find.byType(DriverPhotoViewerPage), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-viewer-image')), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-take')), findsNothing);
  });

  testWidgets('long press does nothing when no photo exists', (tester) async {
    await _pumpApp(tester, FakeDriverPhotoRepository());
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    expect(find.byType(DriverPhotoViewerPage), findsNothing);
    expect(find.byKey(const Key('profile-photo-take')), findsNothing);
  });

  testWidgets('long press does not open the options sheet', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    expect(find.byType(DriverPhotoViewerPage), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-gallery')), findsNothing);
  });

  testWidgets('sheet view opens the same viewer', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-view')));
    await tester.pumpAndSettle();
    expect(find.byType(DriverPhotoViewerPage), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-viewer-close')), findsOneWidget);
  });

  testWidgets('viewer close returns to profile', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-viewer-close')));
    await tester.pumpAndSettle();
    expect(find.byType(DriverPhotoViewerPage), findsNothing);
    expect(find.byKey(const Key('profile-header')), findsOneWidget);
  });

  testWidgets('viewer system back returns to profile', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    // fullscreenDialog uses a close affordance; simulate Android back.
    final popped = await tester.binding.handlePopRoute();
    expect(popped, isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(DriverPhotoViewerPage), findsNothing);
    expect(find.byKey(const Key('profile-header')), findsOneWidget);
  });

  testWidgets('picker cancellation makes no change and skips crop', (
    tester,
  ) async {
    var cropCalls = 0;
    debugDriverPhotoCropOverride = (bytes) async {
      cropCalls += 1;
      return bytes;
    };
    final picker = FakeDriverPhotoPicker();
    final repo = FakeDriverPhotoRepository();
    await _pumpApp(tester, repo, picker: picker);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-gallery')));
    await tester.pumpAndSettle();
    expect(cropCalls, 0);
    expect(repo.replaceCalls, 0);
    expect(find.byType(DriverPhotoCropPage), findsNothing);
    expect(find.byKey(const Key('profile-photo-failed')), findsNothing);
    expect(find.text('AA'), findsWidgets);
  });

  testWidgets('crop cancel does not write', (tester) async {
    debugDriverPhotoCropOverride = (_) async => null;
    final repo = FakeDriverPhotoRepository();
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes();
    await _pumpApp(tester, repo, picker: picker);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-gallery')));
    await tester.pumpAndSettle();
    expect(repo.replaceCalls, 0);
    expect(find.text('AA'), findsWidgets);
  });

  testWidgets('storage failure shows a snackbar and keeps initials', (
    tester,
  ) async {
    debugDriverPhotoCropOverride = (bytes) async => bytes;
    final repo = FakeDriverPhotoRepository()..failReplace = true;
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes();
    await _pumpApp(tester, repo, picker: picker);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-take')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-photo-failed')), findsOneWidget);
    expect(find.text("Couldn't update the profile photo."), findsOneWidget);
    expect(find.text('AA'), findsWidgets);
  });

  testWidgets('arabic photo actions are localized', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo, locale: const Locale('ar'));
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    expect(find.text('عرض الصورة الحالية'), findsOneWidget);
    expect(find.text('التقاط صورة'), findsOneWidget);
    expect(find.text('اختيار من المعرض'), findsOneWidget);
    expect(find.text('إزالة الصورة'), findsOneWidget);
  });

  testWidgets('successful gallery pick updates home and profile after crop', (
    tester,
  ) async {
    final cropped = testJpegBytes(red: 20, green: 180, blue: 40);
    debugDriverPhotoCropOverride = (_) async => cropped;
    final repo = FakeDriverPhotoRepository();
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes();
    await _pumpApp(tester, repo, picker: picker);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-gallery')));
    await tester.pumpAndSettle();
    expect(repo.replaceCalls, 1);
    expect(repo.lastReplacedBytes, cropped);
    expect(repo.photos.containsKey('DR-001'), isTrue);
    expect(find.byType(Image), findsWidgets);

    await tester.tap(find.byKey(const Key('nav-home')));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('successful camera pick updates after crop', (tester) async {
    final cropped = testJpegBytes(red: 5, green: 5, blue: 220);
    debugDriverPhotoCropOverride = (_) async => cropped;
    final repo = FakeDriverPhotoRepository();
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes();
    await _pumpApp(tester, repo, picker: picker);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-take')));
    await tester.pumpAndSettle();
    expect(picker.takeCalls, 1);
    expect(repo.replaceCalls, 1);
    expect(repo.lastReplacedBytes, cropped);
  });

  testWidgets('crop page cancel pops without returning bytes', (tester) async {
    Uint8List? result = testJpegBytes(red: 1);
    await _pumpCropHost(tester, onOpen: (context) async {
      result = await showDriverPhotoCrop(context, testJpegBytes());
    });
    await tester.tap(find.byKey(const Key('open-crop')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(DriverPhotoCropPage), findsOneWidget);
    expect(find.byKey(const Key('profile-photo-crop-cancel-button')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('profile-photo-crop-cancel-button')),
    );
    await tester.tap(find.byKey(const Key('profile-photo-crop-cancel-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(DriverPhotoCropPage), findsNothing);
    expect(result, isNull);
  });

  testWidgets('crop confirm uses light AppPalette action color', (tester) async {
    await _pumpCropHost(
      tester,
      themeMode: ThemeMode.light,
      onOpen: (context) => showDriverPhotoCrop(context, testJpegBytes()),
    );
    await tester.tap(find.byKey(const Key('open-crop')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final confirm = tester.widget<FilledButton>(
      find.byKey(const Key('profile-photo-crop-confirm')),
    );
    expect(
      confirm.style?.backgroundColor?.resolve(const {}),
      AppColors.ink900,
    );
    expect(
      confirm.style?.foregroundColor?.resolve(const {}),
      Colors.white,
    );

    final cancel = tester.widget<OutlinedButton>(
      find.byKey(const Key('profile-photo-crop-cancel-button')),
    );
    expect(
      cancel.style?.foregroundColor?.resolve(const {}),
      AppColors.ink950,
    );
  });

  testWidgets('crop confirm uses dark AppPalette action color', (tester) async {
    await _pumpCropHost(
      tester,
      themeMode: ThemeMode.dark,
      onOpen: (context) => showDriverPhotoCrop(context, testJpegBytes()),
    );
    await tester.tap(find.byKey(const Key('open-crop')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final confirm = tester.widget<FilledButton>(
      find.byKey(const Key('profile-photo-crop-confirm')),
    );
    expect(
      confirm.style?.backgroundColor?.resolve(const {}),
      AppColors.slate100,
    );
    expect(
      confirm.style?.foregroundColor?.resolve(const {}),
      AppColors.ink950,
    );
  });

  testWidgets('options sheet surfaces follow light theme', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo, themeMode: ThemeMode.light);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();

    final take = tester.widget<Text>(find.text('Take photo'));
    expect(take.style?.color, AppColors.ink950);
    final remove = tester.widget<Text>(find.text('Remove photo'));
    expect(remove.style?.color, AppColors.errorLight);

    final bottoms = tester.widgetList<Material>(find.byType(Material));
    expect(
      bottoms.any((m) => m.color == Colors.white),
      isTrue,
    );
  });

  testWidgets('options sheet surfaces follow dark theme', (tester) async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    await _pumpApp(tester, repo, themeMode: ThemeMode.dark);
    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar')));
    await tester.pumpAndSettle();

    final take = tester.widget<Text>(find.text('Take photo'));
    expect(take.style?.color, AppColors.mist50);
    final remove = tester.widget<Text>(find.text('Remove photo'));
    expect(remove.style?.color, AppColors.errorDark);

    final bottoms = tester.widgetList<Material>(find.byType(Material));
    expect(
      bottoms.any((m) => m.color == AppColors.ink900),
      isTrue,
    );
  });

  testWidgets('viewer close remains readable in light theme', (tester) async {
    await _pumpViewer(tester, AppTheme.light);
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: find.byKey(const Key('profile-photo-viewer-close')),
              matching: find.byType(Icon),
            ),
          )
          .color,
      AppColors.ink950,
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppColors.mist50,
    );
  });

  testWidgets('viewer close remains readable in dark theme', (tester) async {
    await _pumpViewer(tester, AppTheme.dark);
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: find.byKey(const Key('profile-photo-viewer-close')),
              matching: find.byType(Icon),
            ),
          )
          .color,
      AppColors.mist50,
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      AppColors.ink950,
    );
  });

  testWidgets('avatar placeholder follows light theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: DriverMark.profile(initials: 'AA', markKey: Key('mark')),
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.widget<Container>(find.byKey(const Key('mark'))).color,
      AppColors.ink900,
    );
    expect(tester.widget<Text>(find.text('AA')).style?.color, AppColors.slate100);
  });

  testWidgets('avatar placeholder follows dark theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: DriverMark.profile(initials: 'AA', markKey: Key('mark')),
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.widget<Container>(find.byKey(const Key('mark'))).color,
      AppColors.slate100,
    );
    expect(tester.widget<Text>(find.text('AA')).style?.color, AppColors.ink900);
  });
}

Future<void> _pumpViewer(WidgetTester tester, ThemeData theme) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: DriverPhotoViewerPage(
        image: MemoryImage(testJpegBytes()),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpCropHost(
  WidgetTester tester, {
  required Future<void> Function(BuildContext context) onOpen,
  ThemeMode themeMode = ThemeMode.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: themeMode == ThemeMode.dark ? AppTheme.dark : AppTheme.light,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const Key('open-crop'),
            onPressed: () => onOpen(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpApp(
  WidgetTester tester,
  FakeDriverPhotoRepository repository, {
  FakeDriverPhotoPicker? picker,
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: themeMode == ThemeMode.dark ? AppTheme.dark : AppTheme.light,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: HomeScope(
        now: () => DateTime(2026, 10, 21, 9),
        driverPhotoRepository: repository,
        driverPhotoPicker: picker ?? FakeDriverPhotoPicker(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
