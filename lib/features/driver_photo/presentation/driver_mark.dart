import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_text_styles.dart';

enum DriverMarkShape { roundedSquare, circle }

/// Shared driver identity mark for Profile and Home.
class DriverMark extends StatelessWidget {
  final String initials;
  final ImageProvider? photo;
  final double size;
  final DriverMarkShape shape;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final String? longPressHint;
  final bool showCameraBadge;
  final bool saving;
  final Key? markKey;

  const DriverMark({
    super.key,
    required this.initials,
    this.photo,
    required this.size,
    required this.shape,
    this.onPressed,
    this.onLongPress,
    this.semanticLabel,
    this.longPressHint,
    this.showCameraBadge = false,
    this.saving = false,
    this.markKey,
  });

  /// Profile badge tile: 64 rounded square with an optional camera action.
  const DriverMark.profile({
    super.key,
    required this.initials,
    this.photo,
    this.onPressed,
    this.onLongPress,
    this.semanticLabel,
    this.longPressHint,
    this.saving = false,
    this.markKey,
  }) : size = 64,
       shape = DriverMarkShape.roundedSquare,
       showCameraBadge = onPressed != null;

  /// Home header mark: 46 circle that opens Profile.
  const DriverMark.home({
    super.key,
    required this.initials,
    this.photo,
    this.onPressed,
    this.semanticLabel,
    this.markKey,
  }) : size = 46,
       shape = DriverMarkShape.circle,
       showCameraBadge = false,
       saving = false,
       onLongPress = null,
       longPressHint = null;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final child = switch (shape) {
      DriverMarkShape.roundedSquare => _RoundedSquareMark(
        markKey: markKey,
        size: size,
        initials: initials,
        photo: photo,
        saving: saving,
        showCameraBadge: showCameraBadge,
        palette: palette,
      ),
      DriverMarkShape.circle => _CircleMark(
        markKey: markKey,
        size: size,
        initials: initials,
        photo: photo,
        palette: palette,
      ),
    };
    if (onPressed == null && onLongPress == null) {
      return ExcludeSemantics(child: child);
    }
    return Semantics(
      button: true,
      label: semanticLabel,
      hint: longPressHint,
      onLongPress: saving ? null : onLongPress,
      child: InkWell(
        onTap: saving ? null : onPressed,
        onLongPress: saving ? null : onLongPress,
        customBorder: shape == DriverMarkShape.circle
            ? const CircleBorder()
            : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: child,
      ),
    );
  }
}

class _RoundedSquareMark extends StatelessWidget {
  final Key? markKey;
  final double size;
  final String initials;
  final ImageProvider? photo;
  final bool saving;
  final bool showCameraBadge;
  final AppPalette palette;

  const _RoundedSquareMark({
    required this.markKey,
    required this.size,
    required this.initials,
    required this.photo,
    required this.saving,
    required this.showCameraBadge,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              key: markKey,
              width: size,
              height: size,
              alignment: Alignment.center,
              color: palette.mark,
              child: _MarkContent(
                initials: initials,
                photo: photo,
                saving: saving,
                initialsStyle: AppTextStyles.title.copyWith(
                  color: palette.onMark,
                ),
                progressColor: palette.onMark,
              ),
            ),
          ),
          if (showCameraBadge)
            PositionedDirectional(
              end: -4,
              bottom: -4,
              child: ExcludeSemantics(
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.hairline),
                  ),
                  child: Icon(
                    Icons.photo_camera_outlined,
                    size: 12,
                    color: palette.title,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CircleMark extends StatelessWidget {
  final Key? markKey;
  final double size;
  final String initials;
  final ImageProvider? photo;
  final AppPalette palette;

  const _CircleMark({
    required this.markKey,
    required this.size,
    required this.initials,
    required this.photo,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: markKey,
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surface,
        shape: BoxShape.circle,
        border: Border.all(color: palette.hairline, width: 1.5),
      ),
      child: ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: _MarkContent(
            initials: initials,
            photo: photo,
            saving: false,
            initialsStyle: AppTextStyles.bodyLarge.copyWith(
              color: palette.title,
              fontWeight: FontWeight.w800,
            ),
            progressColor: palette.title,
          ),
        ),
      ),
    );
  }
}

class _MarkContent extends StatelessWidget {
  final String initials;
  final ImageProvider? photo;
  final bool saving;
  final TextStyle initialsStyle;
  final Color progressColor;

  const _MarkContent({
    required this.initials,
    required this.photo,
    required this.saving,
    required this.initialsStyle,
    required this.progressColor,
  });

  @override
  Widget build(BuildContext context) {
    final image = photo;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (image != null)
          Image(image: image, fit: BoxFit.cover, gaplessPlayback: true)
        else
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(initials, maxLines: 1, style: initialsStyle),
              ),
            ),
          ),
        if (saving)
          ColoredBox(
            color: AppColors.ink950.withValues(alpha: 0.28),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: progressColor,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
