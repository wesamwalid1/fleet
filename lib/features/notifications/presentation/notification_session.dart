import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/ledger_notification_bridge.dart';
import '../domain/entities/app_notification.dart';
import '../domain/local_notification_publisher.dart';
import '../domain/notification_presentation_coordinator.dart';

/// Maps a Flutter lifecycle state to presentation visibility.
///
/// A missing state is not background. Presentation stays off until a real
/// lifecycle value says the app is paused or hidden.
NotificationPresentationVisibility presentationVisibilityFor(
  AppLifecycleState? state,
) {
  return switch (state) {
    null => NotificationPresentationVisibility.inactive,
    AppLifecycleState.resumed => NotificationPresentationVisibility.foreground,
    AppLifecycleState.inactive => NotificationPresentationVisibility.inactive,
    AppLifecycleState.paused => NotificationPresentationVisibility.background,
    AppLifecycleState.hidden => NotificationPresentationVisibility.background,
    AppLifecycleState.detached => NotificationPresentationVisibility.inactive,
  };
}

/// One signed-in driver's presentation session.
///
/// Owns the coordinator and the lifecycle observer. Disposal drops further
/// presentation and does not cancel tray items.
class NotificationSession extends StatefulWidget {
  final String driverId;
  final LocalNotificationPublisher publisher;
  final Widget child;

  const NotificationSession({
    super.key,
    required this.driverId,
    required this.publisher,
    required this.child,
  });

  @override
  State<NotificationSession> createState() => _NotificationSessionState();
}

class _NotificationSessionState extends State<NotificationSession>
    with WidgetsBindingObserver {
  late final NotificationPresentationCoordinator _coordinator;
  late final Future<void> Function(AppNotification notification) _onStored;
  late final LedgerNotificationBridge _bridge;
  late NotificationPresentationVisibility _visibility;

  @override
  void initState() {
    super.initState();
    _bridge = context.read<LedgerNotificationBridge>();
    _visibility = presentationVisibilityFor(
      WidgetsBinding.instance.lifecycleState,
    );
    _coordinator = NotificationPresentationCoordinator(
      signedInDriverId: widget.driverId,
      publisher: widget.publisher,
      visibility: () => _visibility,
      onPresentFailed: (id) {
        debugPrint('notification presentation failed for $id');
      },
    );
    _onStored = _coordinator.present;
    _bridge.onStored = _onStored;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visibility = presentationVisibilityFor(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_bridge.onStored == _onStored) {
      _bridge.onStored = null;
    }
    _coordinator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
