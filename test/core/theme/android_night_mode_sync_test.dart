import 'package:driver_portal_app/core/theme/data/android_night_mode_sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no-ops when not on Android', () async {
    final calls = <String>[];
    final sync = AndroidNightModeSync(
      isAndroid: () => false,
      invoke: (mode) async => calls.add(mode),
    );

    await sync.apply(ThemeMode.dark);
    expect(calls, isEmpty);
  });

  test('sends light dark and system strings', () async {
    final calls = <String>[];
    final sync = AndroidNightModeSync(
      isAndroid: () => true,
      invoke: (mode) async => calls.add(mode),
    );

    await sync.apply(ThemeMode.light);
    await sync.apply(ThemeMode.dark);
    await sync.apply(ThemeMode.system);

    expect(calls, ['light', 'dark', 'system']);
  });

  test('skips duplicate successful mode', () async {
    final calls = <String>[];
    final sync = AndroidNightModeSync(
      isAndroid: () => true,
      invoke: (mode) async => calls.add(mode),
    );

    await sync.apply(ThemeMode.dark);
    await sync.apply(ThemeMode.dark);
    expect(calls, ['dark']);
  });

  test('retries after a failed invoke of the same mode', () async {
    var shouldFail = true;
    final calls = <String>[];
    final sync = AndroidNightModeSync(
      isAndroid: () => true,
      invoke: (mode) async {
        calls.add(mode);
        if (shouldFail) {
          shouldFail = false;
          throw PlatformException(code: 'native');
        }
      },
    );

    await sync.apply(ThemeMode.dark);
    await sync.apply(ThemeMode.dark);
    expect(calls, ['dark', 'dark']);
  });
}
