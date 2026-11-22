import 'package:flutter/foundation.dart';

/// One pending system-notification tap for the whole process.
///
/// The first id wins until the shell consumes it. A second, different id
/// that arrives while one is still pending is ignored. The same id is not
/// queued again while it is pending, opening, or already handled in this
/// signed-in session.
///
/// [clearSession] drops that memory. A later tap can be accepted again.
/// Disposing a signed-in screen does not clear this holder.
class NotificationTapIntents {
  final List<VoidCallback> _listeners = [];
  String? _pending;
  String? _openingId;
  String? _handledId;
  int _generation = 0;

  void addListener(VoidCallback listener) => _listeners.add(listener);

  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  String? get pending => _pending;

  /// Changes on [clearSession]. In-flight work captured the previous value.
  int get generation => _generation;

  String? get handledId => _handledId;

  /// True while a tap is waiting or being opened.
  bool get busy => _pending != null || _openingId != null;

  void submit(String? raw) {
    final id = raw?.trim();
    if (id == null || id.isEmpty) return;
    if (_openingId != null) return;
    if (_pending != null) return;
    if (_handledId == id) return;
    _pending = id;
    _notify();
  }

  /// Takes the pending id, if any, and marks it as the one being opened.
  ({String id, int generation})? claim() {
    final id = _pending;
    if (id == null) return null;
    _pending = null;
    _openingId = id;
    _notify();
    return (id: id, generation: _generation);
  }

  /// Remembers [id] so this session will not open it again.
  void complete(String id, int generation) {
    if (generation != _generation) return;
    if (_openingId == id) _openingId = null;
    _handledId = id;
    _notify();
  }

  /// Drops the in-flight attempt without treating it as handled.
  ///
  /// A later [submit] of the same id can try again. A rebuild finds nothing
  /// pending, so it does not loop.
  void abandon(String id, int generation) {
    if (generation != _generation) return;
    if (_openingId == id) _openingId = null;
    _notify();
  }

  /// Forgets the pending tap and the ids this session already opened.
  void clearSession() {
    _generation += 1;
    _pending = null;
    _openingId = null;
    _handledId = null;
    _notify();
  }

  void _notify() {
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }
}
