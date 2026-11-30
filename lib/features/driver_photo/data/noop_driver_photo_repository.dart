import 'dart:typed_data';

import '../domain/driver_photo.dart';
import '../domain/driver_photo_exception.dart';
import '../domain/driver_photo_repository.dart';

/// Web and unsupported hosts keep the initials fallback.
class NoopDriverPhotoRepository implements DriverPhotoRepository {
  const NoopDriverPhotoRepository();

  @override
  Future<DriverPhoto?> load(String driverId) async => null;

  @override
  Future<void> replaceFromTemporaryFile(
    String driverId,
    String temporaryPath,
  ) async {
    throw const DriverPhotoException();
  }

  @override
  Future<void> replaceFromBytes(String driverId, Uint8List bytes) async {
    throw const DriverPhotoException();
  }

  @override
  Future<void> remove(String driverId) async {
    throw const DriverPhotoException();
  }
}
