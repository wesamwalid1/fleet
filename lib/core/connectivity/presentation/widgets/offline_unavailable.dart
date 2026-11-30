import 'package:flutter/material.dart';

import '../../../theme/app_surfaces.dart';
import '../../../widgets/empty_state.dart';
import 'offline_retry_button.dart';

/// Empty/unavailable state for list screens while offline, with Retry.
class OfflineUnavailable extends StatelessWidget {
  final String title;
  final String hint;
  final String retryLabel;
  final VoidCallback? onRetry;
  final bool retrying;

  const OfflineUnavailable({
    super.key,
    required this.title,
    required this.hint,
    required this.retryLabel,
    this.onRetry,
    this.retrying = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          EmptyState(
            key: const Key('offline-unavailable'),
            icon: Icons.cloud_off_outlined,
            title: title,
            hint: hint,
            iconColor: palette.muted,
            iconBackground: palette.field,
          ),
          const SizedBox(height: 8),
          OfflineRetryButton(
            buttonKey: const Key('offline-unavailable-retry'),
            label: retryLabel,
            onPressed: onRetry,
            loading: retrying,
          ),
        ],
      ),
    );
  }
}
