import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../l10n/app_localizations.dart';
import '../data/android_local_notification_publisher.dart';
import '../data/flutter_android_notification_client.dart';
import '../data/noop_local_notification_publisher.dart';
import '../data/notification_host.dart';
import '../data/notification_tap_source.dart';
import '../domain/entities/app_notification.dart';
import '../domain/local_notification_publisher.dart';
import 'notification_tap_intents.dart';
import 'notification_text.dart';

/// The tray publisher and the one pending tap for this process.
class AppNotificationServices {
  final LocalNotificationPublisher publisher;
  final NotificationTapIntents taps;

  const AppNotificationServices({required this.publisher, required this.taps});
}

/// Builds notification services for this process.
///
/// Android gets one plugin, used both to publish and to receive taps.
/// Every other host, including widget tests whose target platform is Android,
/// gets a publisher that does nothing and never touches the plugin.
/// Initialization does not block the first frame and does not ask for
/// permission.
AppNotificationServices createAppNotificationServices({
  required Locale Function() localeOf,
}) {
  final taps = NotificationTapIntents();
  if (!hostIsAndroid) {
    return AppNotificationServices(
      publisher: const NoopLocalNotificationPublisher(),
      taps: taps,
    );
  }
  final client = FlutterAndroidNotificationClient();
  final source = NotificationTapSource(
    submit: taps.submit,
    readLaunchDetails: client.readLaunchDetails,
  );
  client.onSelected = source.onResponse;
  final publisher = AndroidLocalNotificationPublisher(
    client: client,
    titleOf: (notification) => _copy(notification, localeOf, title: true),
    bodyOf: (notification) => _copy(notification, localeOf, title: false),
  );
  unawaited(
    startAppNotifications(
      initialize: publisher.initialize,
      captureColdStart: source.captureColdStart,
    ),
  );
  return AppNotificationServices(publisher: publisher, taps: taps);
}

String _copy(
  AppNotification notification,
  Locale Function() localeOf, {
  required bool title,
}) {
  final locale = localeOf();
  final l10n = lookupAppLocalizations(
    locale.languageCode == 'ar' ? const Locale('ar') : const Locale('en'),
  );
  final code = locale.toString();
  return title
      ? notificationTitle(l10n, notification, code)
      : notificationBody(l10n, notification, code);
}
