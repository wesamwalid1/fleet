import 'package:flutter/material.dart';

import '../../../theme/app_surfaces.dart';
import '../../../theme/app_text_styles.dart';
import '../../domain/network_status.dart';
import 'offline_retry_button.dart';

/// Compact offline strip shown above authenticated shell content.
class OfflineBanner extends StatelessWidget {
  final NetworkStatus status;
  final String title;
  final String hint;
  final String retryLabel;
  final VoidCallback? onRetry;
  final bool retrying;

  const OfflineBanner({
    super.key,
    required this.status,
    required this.title,
    required this.hint,
    required this.retryLabel,
    this.onRetry,
    this.retrying = false,
  });

  @override
  Widget build(BuildContext context) {
    if (status.isOnline) return const SizedBox.shrink();

    final palette = AppPalette.of(context);

    return Semantics(
      container: true,
      liveRegion: true,
      label: '$title. $hint',
      child: Material(
        key: const Key('offline-banner'),
        color: palette.surface,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.hairline)),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              child: Row(
                children: [
                  Icon(
                    Icons.wifi_off_rounded,
                    color: palette.muted,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: AppTextStyles.rowTitle.copyWith(
                            color: palette.title,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hint,
                          style: AppTextStyles.caption.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OfflineRetryButton(
                    buttonKey: const Key('offline-banner-retry'),
                    label: retryLabel,
                    onPressed: onRetry,
                    loading: retrying,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
