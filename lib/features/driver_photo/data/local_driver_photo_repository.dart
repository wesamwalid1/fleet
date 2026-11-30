import 'dart:io';
import 'dart:typed_data';

import '../domain/driver_photo.dart';
import '../domain/driver_photo_exception.dart';
import '../domain/driver_photo_repository.dart';
import 'driver_photo_normalizer.dart';
import 'local_driver_photo_data_source.dart';

/// Device-local [DriverPhotoRepository] under application support.
class LocalDriverPhotoRepository implements DriverPhotoRepository {
  final LocalDriverPhotoDataSource _store;
  final DriverPhotoNormalizer _normalizer;

  LocalDriverPhotoRepository({
    LocalDriverPhotoDataSource? store,
    this._normalizer = const DriverPhotoNormalizer(),
  }) : _store = store ?? LocalDriverPhotoDataSource();

  @override
  Future<DriverPhoto?> load(String driverId) async {
    final bytes = await _store.readBytes(driverId);
    if (bytes == null) return null;
    return DriverPhoto(bytes);
  }

  @override
  Future<void> replaceFromTemporaryFile(
    String driverId,
    String temporaryPath,
  ) async {
    final source = File(temporaryPath);
    if (!await source.exists()) {
      throw const DriverPhotoException();
    }
    try {
      final raw = await source.readAsBytes();
      await replaceFromBytes(driverId, raw);
    } on DriverPhotoException {
      rethrow;
    } catch (_) {
      throw const DriverPhotoException();
    }
  }

  @override
  Future<void> replaceFromBytes(String driverId, Uint8List bytes) async {
    try {
      final jpeg = _normalizer.normalizeToJpeg(bytes);
      await _store.writeJpegBytes(driverId, jpeg);
    } on DriverPhotoException {
      rethrow;
    } catch (_) {
      throw const DriverPhotoException();
    }
  }

  @override
  Future<void> remove(String driverId) => _store.delete(driverId);
}
