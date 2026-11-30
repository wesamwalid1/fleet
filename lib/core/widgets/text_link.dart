import 'package:flutter/material.dart';

import '../theme/app_surfaces.dart';
import '../theme/app_text_styles.dart';

/// Forward chevron for Home/Profile list links.
///
/// Always points right so Arabic RTL and English LTR match the approved UX.
IconData forwardChevron(BuildContext context) => Icons.chevron_right;

/// Compact text button with a forward chevron, such as "See all".
class TextLink extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const TextLink({super.key, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppPalette.of(context).action,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(48, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.link,
            ),
          ),
          Icon(forwardChevron(context), size: 20),
        ],
      ),
    );
  }
}
