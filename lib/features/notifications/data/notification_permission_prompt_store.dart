import 'package:shared_preferences/shared_preferences.dart';

/// Remembers that this install already pressed Continue on the notification
/// explanation. Dismissal is not stored here.
abstract class NotificationPermissionPromptStore {
  static const requestInitiatedKey =
      'notifications_permission_request_initiated_v1';

  Future<bool> wasRequestInitiated();

  Future<void> markRequestInitiated();
}

class SharedPreferencesNotificationPermissionPromptStore
    implements NotificationPermissionPromptStore {
  final Future<SharedPreferences> Function() preferences;

  SharedPreferencesNotificationPermissionPromptStore({
    this.preferences = SharedPreferences.getInstance,
  });

  @override
  Future<bool> wasRequestInitiated() async {
    final stored = await preferences();
    return stored.getBool(
          NotificationPermissionPromptStore.requestInitiatedKey,
        ) ??
        false;
  }

  @override
  Future<void> markRequestInitiated() async {
    final stored = await preferences();
    final saved = await stored.setBool(
      NotificationPermissionPromptStore.requestInitiatedKey,
      true,
    );
    if (!saved) {
      throw StateError('notification permission request was not recorded');
    }
  }
}
