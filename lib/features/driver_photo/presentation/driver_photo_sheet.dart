import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/haptics/haptics_helper.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import 'driver_photo_crop_page.dart';
import 'driver_photo_cubit.dart';
import 'driver_photo_viewer.dart';

/// Test seam that replaces the crop route with an in-memory crop result.
@visibleForTesting
Future<Uint8List?> Function(Uint8List source)? debugDriverPhotoCropOverride;

Future<void> showDriverPhotoSheet(BuildContext context) {
  final cubit = context.read<DriverPhotoCubit>();
  final height = MediaQuery.sizeOf(context).height;
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxWidth: 640,
      maxHeight: height * 0.92,
    ),
    backgroundColor: palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadii.sheet),
      ),
    ),
    builder: (sheetContext) =>
        BlocProvider.value(value: cubit, child: const _DriverPhotoSheet()),
  );
}

class _DriverPhotoSheet extends StatelessWidget {
  const _DriverPhotoSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final photoState = context.watch<DriverPhotoCubit>().state;
    final hasPhoto = photoState.hasPhoto;
    return SafeArea(
      top: false,
      child: Padding(
        // Match filter sheets: clear the rounded top so the handle is not clipped.
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SheetHandle(),
            const SizedBox(height: 8),
            if (hasPhoto)
              _PhotoActionRow(
                rowKey: const Key('profile-photo-view'),
                icon: Icons.fullscreen_rounded,
                label: l10n.profileViewPhoto,
                onPressed: () => _view(context, photoState.photo),
              ),
            _PhotoActionRow(
              rowKey: const Key('profile-photo-take'),
              icon: Icons.photo_camera_outlined,
              label: l10n.profileTakePhoto,
              onPressed: () => _run(
                context,
                (navContext) => context.read<DriverPhotoCubit>().takePhoto(
                  crop: (bytes) => _crop(navContext, bytes),
                ),
              ),
            ),
            _PhotoActionRow(
              rowKey: const Key('profile-photo-gallery'),
              icon: Icons.image_outlined,
              label: l10n.profileChooseGallery,
              onPressed: () => _run(
                context,
                (navContext) => context.read<DriverPhotoCubit>().chooseGallery(
                  crop: (bytes) => _crop(navContext, bytes),
                ),
              ),
            ),
            if (hasPhoto)
              _PhotoActionRow(
                rowKey: const Key('profile-photo-remove'),
                icon: Icons.delete_outline_rounded,
                label: l10n.profileRemovePhoto,
                destructive: true,
                onPressed: () => _run(
                  context,
                  (_) => context.read<DriverPhotoCubit>().removePhoto(),
                ),
              ),
            SizedBox(height: palette.isDark ? 4 : 0),
          ],
        ),
      ),
    );
  }

  Future<Uint8List?> _crop(BuildContext navContext, Uint8List bytes) {
    final override = debugDriverPhotoCropOverride;
    if (override != null) return override(bytes);
    return showDriverPhotoCrop(navContext, bytes);
  }

  Future<void> _view(BuildContext context, ImageProvider? photo) async {
    if (photo == null) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    Navigator.pop(context);
    await showDriverPhotoViewer(navigator.context, image: photo);
  }

  Future<void> _run(
    BuildContext context,
    Future<DriverPhotoActionResult> Function(BuildContext navContext) action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    Navigator.pop(context);
    final result = await action(navigator.context);
    if (result == DriverPhotoActionResult.failed) {
      HapticsHelper.error();
      messenger.showSnackBar(
        SnackBar(
          key: const Key('profile-photo-failed'),
          content: Text(l10n.profilePhotoFailed),
        ),
      );
    }
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: palette.hairline,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

class _PhotoActionRow extends StatelessWidget {
  final Key rowKey;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool destructive;

  const _PhotoActionRow({
    required this.rowKey,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = destructive ? palette.error : palette.title;
    final iconColor = destructive ? palette.error : palette.muted;
    return Material(
      color: palette.surface,
      child: InkWell(
        key: rowKey,
        onTap: onPressed,
        highlightColor: color.withValues(alpha: 0.06),
        splashColor: color.withValues(alpha: 0.08),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: iconColor),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.body.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
