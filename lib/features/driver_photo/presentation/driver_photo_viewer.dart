import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_surfaces.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the shared full-screen photo viewer above the portal shell.
Future<void> showDriverPhotoViewer(
  BuildContext context, {
  required ImageProvider image,
}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => DriverPhotoViewerPage(image: image),
    ),
  );
}

/// Large photo viewer with pinch-to-zoom. Does not crop the saved image.
class DriverPhotoViewerPage extends StatelessWidget {
  final ImageProvider image;

  const DriverPhotoViewerPage({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = AppPalette.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.systemBars,
      child: Scaffold(
        backgroundColor: palette.ground,
        appBar: AppBar(
          backgroundColor: palette.ground,
          foregroundColor: palette.title,
          elevation: 0,
          leading: IconButton(
            key: const Key('profile-photo-viewer-close'),
            tooltip: l10n.profileClosePhotoViewer,
            icon: Icon(Icons.close_rounded, color: palette.title),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Text(
            l10n.profileViewPhoto,
            style: AppTextStyles.title.copyWith(color: palette.title),
          ),
        ),
        body: SafeArea(
          child: ColoredBox(
            color: palette.ground,
            child: Center(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: Image(
                  key: const Key('profile-photo-viewer-image'),
                  image: image,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.profilePhotoFailed,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.body.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
