import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the square crop screen. Returns cropped bytes, or null on cancel.
Future<Uint8List?> showDriverPhotoCrop(
  BuildContext context,
  Uint8List source,
) {
  return Navigator.of(context, rootNavigator: true).push<Uint8List>(
    MaterialPageRoute<Uint8List>(
      fullscreenDialog: true,
      builder: (_) => DriverPhotoCropPage(source: source),
    ),
  );
}

/// Fixed 1:1 crop with pan/zoom. Confirm pops cropped bytes; back cancels.
class DriverPhotoCropPage extends StatefulWidget {
  final Uint8List source;

  const DriverPhotoCropPage({super.key, required this.source});

  @override
  State<DriverPhotoCropPage> createState() => _DriverPhotoCropPageState();
}

class _DriverPhotoCropPageState extends State<DriverPhotoCropPage> {
  final _controller = CropController();
  var _ready = false;
  var _cropping = false;
  var _failed = false;

  void _confirm() {
    if (!_ready || _cropping || _failed) return;
    setState(() => _cropping = true);
    _controller.crop();
  }

  void _onCropped(CropResult result) {
    if (!mounted) return;
    switch (result) {
      case CropSuccess(:final croppedImage):
        if (croppedImage.isEmpty) {
          setState(() {
            _cropping = false;
            _failed = true;
          });
          return;
        }
        Navigator.of(context).pop(croppedImage);
      case CropFailure():
        setState(() {
          _cropping = false;
          _failed = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    final buttonText = Theme.of(
      context,
    ).textTheme.labelLarge?.merge(AppTextStyles.buttonLarge);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.systemBars,
      child: Scaffold(
        backgroundColor: palette.ground,
        appBar: AppBar(
          backgroundColor: palette.ground,
          foregroundColor: palette.title,
          elevation: 0,
          leading: IconButton(
            key: const Key('profile-photo-crop-cancel'),
            tooltip: l10n.profileCropCancel,
            icon: Icon(Icons.close_rounded, color: palette.title),
            onPressed: _cropping ? null : () => Navigator.of(context).pop(),
          ),
          title: Text(
            l10n.profileCropTitle,
            style: AppTextStyles.title.copyWith(color: palette.title),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ColoredBox(
                      color: palette.surface,
                      child: Crop(
                        key: const Key('profile-photo-cropper'),
                        image: widget.source,
                        controller: _controller,
                        aspectRatio: 1,
                        interactive: true,
                        fixCropRect: true,
                        baseColor: palette.ground,
                        maskColor: AppColors.ink950.withValues(alpha: 0.55),
                        cornerDotBuilder: (_, _) =>
                            DotControl(color: palette.mark),
                        progressIndicator: Center(
                          child: CircularProgressIndicator(
                            color: palette.action,
                          ),
                        ),
                        onStatusChanged: (status) {
                          if (!mounted) return;
                          if (status == CropStatus.ready) {
                            setState(() {
                              _ready = true;
                              _failed = false;
                            });
                          }
                        },
                        onCropped: _onCropped,
                      ),
                    ),
                  ),
                ),
              ),
              if (_failed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    l10n.profilePhotoFailed,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(color: palette.error),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('profile-photo-crop-cancel-button'),
                        onPressed: _cropping
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.title,
                          backgroundColor: palette.surface,
                          disabledForegroundColor: palette.muted,
                          side: BorderSide(color: palette.fieldBorder),
                          minimumSize: const Size.fromHeight(56),
                          shape: shape,
                          textStyle: buttonText,
                        ),
                        child: Text(l10n.profileCropCancel),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        key: const Key('profile-photo-crop-confirm'),
                        onPressed: (_ready && !_cropping && !_failed)
                            ? _confirm
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.action,
                          foregroundColor: palette.onAction,
                          disabledBackgroundColor: palette.field,
                          disabledForegroundColor: palette.muted,
                          minimumSize: const Size.fromHeight(56),
                          shape: shape,
                          textStyle: buttonText,
                        ),
                        child: _cropping
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: palette.onAction,
                                ),
                              )
                            : Text(l10n.profileCropConfirm),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
