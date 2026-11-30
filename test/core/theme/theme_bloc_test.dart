import 'package:driver_portal_app/core/theme/data/android_night_mode_sync.dart';
import 'package:driver_portal_app/core/theme/domain/theme_repository.dart';
import 'package:driver_portal_app/core/theme/presentation/bloc/theme_bloc.dart';
import 'package:driver_portal_app/core/theme/presentation/bloc/theme_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaults to light when no initial mode is provided', () {
    final repository = _MemoryThemeRepository();
    final bloc = ThemeBloc(repository, nightModeSync: _FakeNightModeSync());
    addTearDown(bloc.close);

    expect(bloc.state.mode, ThemeMode.light);
    expect(repository.saved, isNull);
  });

  test('seeds dark before any events', () {
    final repository = _MemoryThemeRepository(ThemeMode.dark);
    final bloc = ThemeBloc(
      repository,
      initialMode: ThemeMode.dark,
      nightModeSync: _FakeNightModeSync(),
    );
    addTearDown(bloc.close);

    expect(bloc.state.mode, ThemeMode.dark);
  });

  test('seeds light explicitly', () {
    final bloc = ThemeBloc(
      _MemoryThemeRepository(ThemeMode.light),
      initialMode: ThemeMode.light,
      nightModeSync: _FakeNightModeSync(),
    );
    addTearDown(bloc.close);

    expect(bloc.state.mode, ThemeMode.light);
  });

  test('seeds system', () {
    final bloc = ThemeBloc(
      _MemoryThemeRepository(ThemeMode.system),
      initialMode: ThemeMode.system,
      nightModeSync: _FakeNightModeSync(),
    );
    addTearDown(bloc.close);

    expect(bloc.state.mode, ThemeMode.system);
  });

  test('selecting light persists and syncs native light', () async {
    final repository = _MemoryThemeRepository();
    final sync = _FakeNightModeSync();
    final bloc = ThemeBloc(repository, nightModeSync: sync);
    addTearDown(bloc.close);

    bloc.add(const ThemeModeSelected(ThemeMode.light));
    await bloc.stream.first;
    await pumpEventQueue();

    expect(repository.saved, ThemeMode.light);
    expect(sync.modes, [ThemeMode.light]);
  });

  test('selecting dark persists and syncs native dark', () async {
    final repository = _MemoryThemeRepository();
    final sync = _FakeNightModeSync();
    final bloc = ThemeBloc(repository, nightModeSync: sync);
    addTearDown(bloc.close);

    bloc.add(const ThemeModeSelected(ThemeMode.dark));
    await bloc.stream.first;
    await pumpEventQueue();

    expect(repository.saved, ThemeMode.dark);
    expect(sync.modes, [ThemeMode.dark]);
  });

  test('selecting system persists and syncs native system', () async {
    final repository = _MemoryThemeRepository();
    final sync = _FakeNightModeSync();
    final bloc = ThemeBloc(repository, nightModeSync: sync);
    addTearDown(bloc.close);

    bloc.add(const ThemeModeSelected(ThemeMode.system));
    await bloc.stream.first;
    await pumpEventQueue();

    expect(repository.saved, ThemeMode.system);
    expect(sync.modes, [ThemeMode.system]);
  });

  test('native sync failure does not fail theme selection', () async {
    final repository = _MemoryThemeRepository();
    final sync = _FakeNightModeSync()..throwOnApply = true;
    final bloc = ThemeBloc(repository, nightModeSync: sync);
    addTearDown(bloc.close);

    bloc.add(const ThemeModeSelected(ThemeMode.dark));
    await bloc.stream.first;
    await pumpEventQueue();

    expect(bloc.state.mode, ThemeMode.dark);
    expect(repository.saved, ThemeMode.dark);
  });

  test('persistence failure does not sync native', () async {
    final repository = _MemoryThemeRepository()..throwOnSave = true;
    final sync = _FakeNightModeSync();
    final bloc = ThemeBloc(repository, nightModeSync: sync);
    addTearDown(bloc.close);

    bloc.add(const ThemeModeSelected(ThemeMode.dark));
    await bloc.stream.first;
    await pumpEventQueue();

    expect(bloc.state.mode, ThemeMode.dark);
    expect(repository.saved, isNull);
    expect(sync.modes, isEmpty);
  });

  test('rapid selections leave native on the latest mode', () async {
    final repository = _MemoryThemeRepository();
    final sync = _FakeNightModeSync()..delay = const Duration(milliseconds: 30);
    final bloc = ThemeBloc(repository, nightModeSync: sync);
    addTearDown(bloc.close);

    bloc.add(const ThemeModeSelected(ThemeMode.dark));
    bloc.add(const ThemeModeSelected(ThemeMode.light));
    bloc.add(const ThemeModeSelected(ThemeMode.system));
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await pumpEventQueue();

    expect(bloc.state.mode, ThemeMode.system);
    expect(repository.saved, ThemeMode.system);
    expect(sync.modes.last, ThemeMode.system);
  });
}

class _MemoryThemeRepository implements ThemeRepository {
  ThemeMode? saved;
  var throwOnSave = false;

  _MemoryThemeRepository([this.saved]);

  @override
  Future<ThemeMode?> read() async => saved;

  @override
  Future<void> save(ThemeMode mode) async {
    if (throwOnSave) throw StateError('save failed');
    saved = mode;
  }
}

class _FakeNightModeSync extends AndroidNightModeSync {
  final modes = <ThemeMode>[];
  var throwOnApply = false;
  Duration delay = Duration.zero;

  _FakeNightModeSync()
    : super(
        isAndroid: () => true,
        invoke: (_) async {},
      );

  @override
  Future<void> apply(ThemeMode mode) async {
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (throwOnApply) throw StateError('native failed');
    modes.add(mode);
    await super.apply(mode);
  }
}
