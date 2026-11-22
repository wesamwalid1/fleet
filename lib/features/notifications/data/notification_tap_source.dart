import 'package:flutter/foundation.dart';

/// A plugin response reduced to the fields the app is willing to trust.
class NotificationTapEvent {
  final String? payload;
  final bool selected;

  /// True when Android started the process from this notification.
  final bool launched;

  const NotificationTapEvent({
    this.payload,
    this.selected = false,
    this.launched = true,
  });
}

/// Turns warm callbacks and one cold-start read into pending Inbox ids.
///
/// Null, empty, and non-selection responses are ignored. The launch intent
/// is read once per process; the plugin does not clear it.
class NotificationTapSource {
  final void Function(String? id) submit;
  final Future<NotificationTapEvent?> Function() readLaunchDetails;
  var _coldStartRead = false;

  NotificationTapSource({
    required this.submit,
    required this.readLaunchDetails,
  });

  void onResponse(NotificationTapEvent event) {
    if (!event.selected) return;
    submit(event.payload);
  }

  Future<void> captureColdStart() async {
    if (_coldStartRead) return;
    _coldStartRead = true;
    try {
      final event = await readLaunchDetails();
      if (event == null || !event.launched) return;
      onResponse(event);
    } catch (_) {
      debugPrint('notification launch details failed');
    }
  }
}

/// Runs publisher setup and the one cold-start read without escaping.
Future<void> startAppNotifications({
  required Future<void> Function() initialize,
  required Future<void> Function() captureColdStart,
}) async {
  try {
    await initialize();
  } catch (_) {
    debugPrint('notification publisher initialization failed');
  }
  try {
    await captureColdStart();
  } catch (_) {
    debugPrint('notification launch details failed');
  }
}
