import 'dart:typed_data';

import 'package:driver_portal_app/features/driver_photo/domain/driver_photo.dart';
import 'package:driver_portal_app/features/driver_photo/domain/driver_photo_exception.dart';
import 'package:driver_portal_app/features/driver_photo/domain/driver_photo_picker.dart';
import 'package:driver_portal_app/features/driver_photo/domain/driver_photo_repository.dart';
import 'package:image/image.dart' as img;

Uint8List testJpegBytes({int red = 200, int green = 40, int blue = 40}) {
  final image = img.Image(width: 8, height: 8);
  img.fill(image, color: img.ColorRgb8(red, green, blue));
  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}

class FakeDriverPhotoRepository implements DriverPhotoRepository {
  final Map<String, Uint8List> photos = {};
  var failReplace = false;
  var failRemove = false;
  var loads = 0;
  var replaceCalls = 0;
  var lastReplacedBytes = Uint8List(0);

  @override
  Future<DriverPhoto?> load(String driverId) async {
    loads += 1;
    final bytes = photos[driverId];
    if (bytes == null) return null;
    return DriverPhoto(bytes);
  }

  @override
  Future<void> replaceFromTemporaryFile(
    String driverId,
    String temporaryPath,
  ) async {
    await replaceFromBytes(driverId, testJpegBytes(red: 40, green: 160, blue: 80));
  }

  @override
  Future<void> replaceFromBytes(String driverId, Uint8List bytes) async {
    replaceCalls += 1;
    if (failReplace) throw const DriverPhotoException();
    lastReplacedBytes = bytes;
    photos[driverId] = bytes;
  }

  @override
  Future<void> remove(String driverId) async {
    if (failRemove) throw const DriverPhotoException();
    photos.remove(driverId);
  }
}

class FakeDriverPhotoPicker implements DriverPhotoPicker {
  Uint8List? nextBytes;
  var throwOnPick = false;
  var takeCalls = 0;
  var galleryCalls = 0;

  @override
  Future<DriverPhotoPick?> takePhoto() async {
    takeCalls += 1;
    if (throwOnPick) throw const DriverPhotoException();
    final bytes = nextBytes;
    if (bytes == null) return null;
    return DriverPhotoPick(bytes);
  }

  @override
  Future<DriverPhotoPick?> chooseGallery() async {
    galleryCalls += 1;
    if (throwOnPick) throw const DriverPhotoException();
    final bytes = nextBytes;
    if (bytes == null) return null;
    return DriverPhotoPick(bytes);
  }
}
