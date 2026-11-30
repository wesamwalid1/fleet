import 'dart:typed_data';

import 'driver_photo.dart';

/// Persistent profile photos keyed by driver id.
///
/// Implementations own storage details. Presentation never sees paths.
abstract class DriverPhotoRepository {
  /// The photo for [driverId], or null when none is stored.
  Future<DriverPhoto?> load(String driverId);

  /// Replaces the photo from a temporary picker file.
  ///
  /// Copies and normalizes into application storage. The previous photo is
  /// kept when the write fails. Throws [DriverPhotoException] on failure.
  Future<void> replaceFromTemporaryFile(String driverId, String temporaryPath);

  /// Replaces the photo from already-loaded image [bytes].
  ///
  /// Used after an in-memory crop so the UI does not write an extra temp
  /// file before normalization. Bytes are still normalized to JPEG. The
  /// previous photo is kept when the write fails.
  Future<void> replaceFromBytes(String driverId, Uint8List bytes);

  /// Deletes the photo for [driverId]. Other drivers are untouched.
  ///
  /// Throws [DriverPhotoException] when an existing photo cannot be removed.
  Future<void> remove(String driverId);
}
