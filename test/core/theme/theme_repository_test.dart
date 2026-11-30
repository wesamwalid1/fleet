import 'package:driver_portal_app/core/theme/data/theme_repository_impl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ThemeRepositoryImpl repository;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = const ThemeRepositoryImpl();
  });

  test('missing preference reads as null (caller falls back to light)', () async {
    expect(await repository.read(), isNull);
  });

  test('invalid stored value reads as null (caller falls back to light)', () async {
    SharedPreferences.setMockInitialValues({
      ThemeRepositoryImpl.storageKey: 'not-a-theme',
    });
    expect(await repository.read(), isNull);
  });

  test('reads and writes light, dark, and system', () async {
    for (final mode in ThemeMode.values) {
      await repository.save(mode);
      expect(await repository.read(), mode);
    }
  });
}
