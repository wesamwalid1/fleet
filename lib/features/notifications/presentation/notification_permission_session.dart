import 'package:flutter/widgets.dart';

/// Dismissal and notification-destination memory for one signed-in route.
///
/// A [HomeScope] owns one instance. Logout disposes that route, so the next
/// sign-in starts over. The Continue preference is stored elsewhere and is
/// not cleared here.
class NotificationPermissionPromptSession {
  final List<VoidCallback> _listeners = [];
  var quiet = false;

  /// True after a notification tap opened a destination, until Home is showing.
  var destinationOpen = false;

  void addListener(VoidCallback listener) => _listeners.add(listener);

  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  void quietThisSession() => quiet = true;

  /// The shell opened a notification destination. The explanation waits.
  void noteDestinationOpened() {
    if (destinationOpen) return;
    destinationOpen = true;
    _notify();
  }

  /// The shell is showing Home again. The explanation may be considered.
  void noteHomeVisible() {
    if (!destinationOpen) return;
    destinationOpen = false;
    _notify();
  }

  void _notify() {
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }
}

/// Owns the permission session for as long as the signed-in route is mounted.
class NotificationPermissionAnchor extends StatefulWidget {
  final Widget child;

  const NotificationPermissionAnchor({super.key, required this.child});

  static NotificationPermissionPromptSession? maybeOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<_PermissionSessionScope>()
        ?.session;
  }

  @override
  State<NotificationPermissionAnchor> createState() =>
      _NotificationPermissionAnchorState();
}

class _NotificationPermissionAnchorState
    extends State<NotificationPermissionAnchor> {
  final _session = NotificationPermissionPromptSession();

  @override
  Widget build(BuildContext context) {
    return _PermissionSessionScope(session: _session, child: widget.child);
  }
}

class _PermissionSessionScope extends InheritedWidget {
  final NotificationPermissionPromptSession session;

  const _PermissionSessionScope({required this.session, required super.child});

  @override
  bool updateShouldNotify(_PermissionSessionScope oldWidget) {
    return session != oldWidget.session;
  }
}
