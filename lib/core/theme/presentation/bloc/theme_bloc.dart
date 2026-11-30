import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/android_night_mode_sync.dart';
import '../../domain/theme_repository.dart';
import 'theme_event.dart';
import 'theme_state.dart';

class ThemeBloc extends Bloc<ThemeEvent, ThemePreferenceState> {
  final ThemeRepository _repository;
  final AndroidNightModeSync _nightModeSync;

  /// Guards against an older native sync finishing after a newer selection.
  var _nativeSyncGeneration = 0;

  /// [initialMode] is resolved before [runApp] (or by tests) so the first
  /// [MaterialApp] frame already matches the saved preference.
  ThemeBloc(
    this._repository, {
    ThemeMode initialMode = ThemeMode.light,
    AndroidNightModeSync? nightModeSync,
  }) : _nightModeSync = nightModeSync ?? AndroidNightModeSync(),
       super(ThemePreferenceState(mode: initialMode)) {
    on<ThemeModeSelected>(_onSelected);
  }

  Future<void> _onSelected(
    ThemeModeSelected event,
    Emitter<ThemePreferenceState> emit,
  ) async {
    emit(ThemePreferenceState(mode: event.mode));
    final generation = ++_nativeSyncGeneration;
    try {
      await _repository.save(event.mode);
    } catch (_) {
      // Keep the in-memory selection; do not claim native sync succeeded.
      return;
    }
    if (generation != _nativeSyncGeneration) return;
    try {
      await _nightModeSync.apply(event.mode);
    } catch (_) {
      // Native sync must never undo a successful Flutter theme change.
    }
  }
}
