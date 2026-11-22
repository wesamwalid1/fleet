import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../l10n/app_localizations.dart';
import '../data/android_sdk_int.dart';
import '../data/notification_permission_prompt_store.dart';
import '../domain/local_notification_publisher.dart';
import 'notification_permission_session.dart';
import 'notification_tap_intents.dart';

/// Shows the notification explanation after the signed-in shell's first frame.
///
/// The system prompt runs only after Continue has been saved. A dismissal,
/// an unreadable status, or a failed save does not request permission.
class NotificationPermissionPrompt extends StatefulWidget {
  final Widget child;
  final LocalNotificationPublisher publisher;
  final NotificationPermissionPromptStore store;
  final NotificationPermissionPromptSession session;
  final int Function() sdkInt;
  final NotificationTapIntents? taps;

  const NotificationPermissionPrompt({
    super.key,
    required this.child,
    required this.publisher,
    required this.store,
    required this.session,
    required this.sdkInt,
    this.taps,
  });

  @override
  State<NotificationPermissionPrompt> createState() =>
      _NotificationPermissionPromptState();
}

class _NotificationPermissionPromptState
    extends State<NotificationPermissionPrompt> {
  var _frameReady = false;
  var _busy = false;
  var _sheetOpen = false;
  var _statusUnreadable = false;
  NotificationTapIntents? _taps;

  @override
  void initState() {
    super.initState();
    _taps = widget.taps ?? _readTaps();
    _taps?.addListener(_onTaps);
    widget.session.addListener(_onSession);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _frameReady = true;
      if (mounted) _consider();
    });
  }

  NotificationTapIntents? _readTaps() {
    try {
      return context.read<NotificationTapIntents>();
    } catch (_) {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? false;
    if (_frameReady && current) _consider();
  }

  @override
  void dispose() {
    _taps?.removeListener(_onTaps);
    widget.session.removeListener(_onSession);
    super.dispose();
  }

  void _onTaps() {
    if (mounted) _consider();
  }

  void _onSession() {
    if (mounted) _consider();
  }

  Future<void> _consider() async {
    if (!_frameReady ||
        !mounted ||
        _busy ||
        _sheetOpen ||
        _statusUnreadable ||
        widget.session.quiet ||
        widget.session.destinationOpen) {
      return;
    }
    if (widget.sdkInt() < 33) return;
    if (_taps?.busy == true) return;
    if (ModalRoute.isCurrentOf(context) == false) return;
    _busy = true;
    try {
      final LocalNotificationPermission status;
      try {
        status = await widget.publisher.permissionStatus();
      } catch (_) {
        _statusUnreadable = true;
        return;
      }
      if (!mounted || widget.session.quiet) return;
      if (status == LocalNotificationPermission.granted) return;
      final bool initiated;
      try {
        initiated = await widget.store.wasRequestInitiated();
      } catch (_) {
        return;
      }
      if (!mounted || initiated || widget.session.quiet) return;
      if (widget.session.destinationOpen) return;
      if (_taps?.busy == true) return;
      if (ModalRoute.isCurrentOf(context) == false) return;
      _sheetOpen = true;
      final continued = await showAppSheet<bool>(
        context: context,
        builder: (context) => const NotificationPermissionSheet(),
      );
      _sheetOpen = false;
      if (!mounted) return;
      if (continued != true) {
        widget.session.quietThisSession();
        return;
      }
      try {
        await widget.store.markRequestInitiated();
      } catch (_) {
        widget.session.quietThisSession();
        return;
      }
      try {
        await widget.publisher.requestPermission();
      } catch (_) {}
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ModalRoute.isCurrentOf(context);
    return widget.child;
  }
}

class NotificationPermissionSheet extends StatelessWidget {
  const NotificationPermissionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final buttonText = Theme.of(context).textTheme.labelLarge
        ?.merge(AppTextStyles.buttonLarge);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                l10n.notificationPermissionTitle,
                style: AppTextStyles.sheetTitle.copyWith(color: palette.title),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.notificationPermissionBody,
              style: AppTextStyles.body.copyWith(color: palette.body),
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('notification-permission-continue'),
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: palette.action,
                foregroundColor: palette.onAction,
                minimumSize: const Size.fromHeight(56),
                shape: shape,
                textStyle: buttonText,
              ),
              child: Text(l10n.notificationPermissionContinue),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('notification-permission-not-now'),
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(
                foregroundColor: palette.title,
                minimumSize: const Size.fromHeight(48),
                textStyle: buttonText,
              ),
              child: Text(l10n.notificationPermissionNotNow),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the explanation for the signed-in route's session.
///
/// The session comes from [session] or the [NotificationPermissionAnchor]
/// above this host. The host does not allocate one.
class NotificationPermissionPromptHost extends StatefulWidget {
  final Widget child;
  final LocalNotificationPublisher publisher;
  final int Function()? sdkInt;
  final NotificationPermissionPromptStore? store;
  final NotificationPermissionPromptSession? session;

  const NotificationPermissionPromptHost({
    super.key,
    required this.child,
    required this.publisher,
    this.sdkInt,
    this.store,
    this.session,
  });

  @override
  State<NotificationPermissionPromptHost> createState() =>
      _NotificationPermissionPromptHostState();
}

class _NotificationPermissionPromptHostState
    extends State<NotificationPermissionPromptHost> {
  late final NotificationPermissionPromptSession _session;
  late final NotificationPermissionPromptStore _store;

  @override
  void initState() {
    super.initState();
    final session =
        widget.session ?? NotificationPermissionAnchor.maybeOf(context);
    if (session == null) {
      throw StateError(
        'Notification permission session is missing from the signed-in route',
      );
    }
    _session = session;
    _store =
        widget.store ?? SharedPreferencesNotificationPermissionPromptStore();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationPermissionPrompt(
      publisher: widget.publisher,
      store: _store,
      session: _session,
      sdkInt: widget.sdkInt ?? readAndroidSdkInt,
      child: widget.child,
    );
  }
}
