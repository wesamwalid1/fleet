import 'dart:typed_data';

/// One image selection from the camera or gallery.
class DriverPhotoPick {
  /// Bounded image bytes from the platform picker.
  final Uint8List bytes;

  const DriverPhotoPick(this.bytes);
}

/// Captures or selects a profile photo. Cancellation returns null.
abstract class DriverPhotoPicker {
  Future<DriverPhotoPick?> takePhoto();

  Future<DriverPhotoPick?> chooseGallery();
}
