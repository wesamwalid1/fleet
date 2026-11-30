import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../domain/driver_photo_exception.dart';
import '../domain/driver_photo_picker.dart';

/// Camera and gallery selection for the profile photo.
class DeviceDriverPhotoPicker implements DriverPhotoPicker {
  static const maxEdge = 1024;
  static const jpegQuality = 85;

  final ImagePicker _images;

  DeviceDriverPhotoPicker({ImagePicker? images})
    : _images = images ?? ImagePicker();

  @override
  Future<DriverPhotoPick?> takePhoto() => _pick(ImageSource.camera);

  @override
  Future<DriverPhotoPick?> chooseGallery() => _pick(ImageSource.gallery);

  Future<DriverPhotoPick?> _pick(ImageSource source) async {
    try {
      final file = await _images.pickImage(
        source: source,
        maxWidth: maxEdge.toDouble(),
        maxHeight: maxEdge.toDouble(),
        imageQuality: jpegQuality,
      );
      if (file == null) return null;
      final bytes = Uint8List.fromList(await file.readAsBytes());
      if (bytes.isEmpty) throw const DriverPhotoException();
      return DriverPhotoPick(bytes);
    } on DriverPhotoException {
      rethrow;
    } catch (_) {
      throw const DriverPhotoException();
    }
  }
}
