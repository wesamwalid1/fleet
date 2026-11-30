import 'package:flutter/material.dart';

import '../../../theme/app_surfaces.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_theme.dart';

/// Shared Offline Mode Retry control: stable navy fill + accent label in both
/// themes. Used by the global banner and page-level unavailable state.
class OfflineRetryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final Key? buttonKey;

  const OfflineRetryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.buttonKey,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final enabled = onPressed != null && !loading;

    return FilledButton(
      key: buttonKey,
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: palette.ink,
        foregroundColor: palette.accent,
        disabledBackgroundColor: palette.ink.withValues(alpha: 0.55),
        disabledForegroundColor: palette.accent.withValues(alpha: 0.55),
        minimumSize: const Size(72, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.control),
        ),
        textStyle: AppTextStyles.buttonLarge.copyWith(fontSize: 14),
      ),
      child: loading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.accent,
              ),
            )
          : Text(label),
    );
  }
}
