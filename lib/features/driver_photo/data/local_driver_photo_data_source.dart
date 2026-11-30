import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/driver_photo_exception.dart';
import 'driver_photo_normalizer.dart';
import 'driver_photo_paths.dart';

/// File and preference IO for profile photos.
///
/// Replacement is versioned: write temp → validate → promote to a new unique
/// final name → update metadata → delete the previous version. The old file
/// stays recoverable until metadata points at the new file.
class LocalDriverPhotoDataSource {
  final Future<Directory> Function() supportDirectory;
  final Future<SharedPreferences> Function() preferences;
  final String Function() versionToken;
  final Future<void> Function(File temporary, File destination)? promoteFile;
  final Future<bool> Function(
    SharedPreferences prefs,
    String key,
    String value,
  )?
  writeMetadata;

  LocalDriverPhotoDataSource({
    Future<Directory> Function()? supportDirectory,
    Future<SharedPreferences> Function()? preferences,
    String Function()? versionToken,
    this.promoteFile,
    this.writeMetadata,
  }) : supportDirectory = supportDirectory ?? getApplicationSupportDirectory,
       preferences = preferences ?? SharedPreferences.getInstance,
       versionToken = versionToken ?? _defaultVersionToken;

  Future<Uint8List?> readBytes(String driverId) async {
    await cleanupOrphans(driverId);
    final file = await _resolvedPhotoFile(driverId);
    if (file == null) return null;
    try {
      final bytes = await file.readAsBytes();
      if (!isJpegBytes(bytes)) {
        await _clearMetadata(driverId);
        await cleanupOrphans(driverId);
        return null;
      }
      return bytes;
    } on FileSystemException {
      await _clearMetadata(driverId);
      await cleanupOrphans(driverId);
      return null;
    }
  }

  /// Persists already-normalized JPEG [bytes] for [driverId].
  Future<void> writeJpegBytes(String driverId, Uint8List bytes) async {
    if (!isJpegBytes(bytes)) {
      throw const DriverPhotoException();
    }

    final photos = await _photosDirectory();
    final prefs = await preferences();
    final previousRelative = prefs.getString(
      driverPhotoPreferenceKey(driverId),
    );
    final version = versionToken();
    final tempRelative = driverPhotoTempRelativePath(driverId, version);
    final finalRelative = driverPhotoVersionedRelativePath(driverId, version);
    final temp = File(p.join(photos.parent.path, tempRelative));
    final dest = File(p.join(photos.parent.path, finalRelative));

    if (!_isInsidePhotos(photos, temp.path) ||
        !_isInsidePhotos(photos, dest.path)) {
      throw const DriverPhotoException();
    }

    var metadataCommitted = false;
    var promotedNewFile = false;
    try {
      await temp.parent.create(recursive: true);
      await temp.writeAsBytes(bytes, flush: true);
      final written = await temp.readAsBytes();
      if (!isJpegBytes(written)) {
        throw const DriverPhotoException();
      }

      if (await dest.exists()) {
        // Version tokens must be unique; colliding finals are not overwritten.
        throw const DriverPhotoException();
      }

      final promote = promoteFile ?? _defaultPromote;
      await promote(temp, dest);
      promotedNewFile = true;

      if (!await dest.exists() || !isJpegBytes(await dest.readAsBytes())) {
        throw const DriverPhotoException();
      }

      final saved = writeMetadata != null
          ? await writeMetadata!(
              prefs,
              driverPhotoPreferenceKey(driverId),
              finalRelative,
            )
          : await prefs.setString(
              driverPhotoPreferenceKey(driverId),
              finalRelative,
            );
      if (!saved) {
        throw const DriverPhotoException();
      }
      metadataCommitted = true;

      if (previousRelative != null &&
          previousRelative.isNotEmpty &&
          previousRelative != finalRelative) {
        await _deleteRelativeIfOwned(photos, driverId, previousRelative);
      }
      await cleanupOrphans(driverId);
    } catch (error) {
      if (!metadataCommitted) {
        await _deleteQuietly(temp);
        // Only remove the new final we promoted — never a pre-existing photo.
        if (promotedNewFile) await _deleteQuietly(dest);
      }
      if (error is DriverPhotoException) rethrow;
      throw const DriverPhotoException();
    }
  }

  Future<void> delete(String driverId) async {
    final photos = await _photosDirectory();
    final prefs = await preferences();
    final relative = prefs.getString(driverPhotoPreferenceKey(driverId));
    try {
      if (relative != null && relative.isNotEmpty) {
        await _deleteRelativeIfOwned(photos, driverId, relative);
      }
      await _clearMetadata(driverId);
      await cleanupOrphans(driverId);
    } catch (_) {
      throw const DriverPhotoException();
    }
  }

  /// Removes stale temps and unreferenced versions for [driverId] only.
  Future<void> cleanupOrphans(String driverId) async {
    final photos = await _photosDirectory();
    if (!await photos.exists()) return;

    final prefs = await preferences();
    final referenced = prefs.getString(driverPhotoPreferenceKey(driverId));
    final referencedName = referenced == null || referenced.isEmpty
        ? null
        : p.basename(referenced);

    await for (final entity in photos.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!isOwnedDriverPhotoFileName(driverId, name)) continue;
      if (!_isInsidePhotos(photos, entity.path)) continue;

      final isTemp = name.endsWith('.tmp');
      final keep =
          !isTemp && referencedName != null && name == referencedName;
      if (keep) continue;
      await _deleteQuietly(entity);
    }
  }

  Future<Directory> _photosDirectory() async {
    final root = await supportDirectory();
    final photos = Directory(p.join(root.path, driverPhotosDirectoryName));
    if (!await photos.exists()) {
      await photos.create(recursive: true);
    }
    return photos;
  }

  Future<File?> _resolvedPhotoFile(String driverId) async {
    final prefs = await preferences();
    final relative = prefs.getString(driverPhotoPreferenceKey(driverId));
    if (relative == null || relative.isEmpty) {
      return null;
    }
    final photos = await _photosDirectory();
    final absolute = p.normalize(p.join(photos.parent.path, relative));
    if (!_isInsidePhotos(photos, absolute)) {
      await _clearMetadata(driverId);
      return null;
    }
    final name = p.basename(absolute);
    if (!isOwnedDriverPhotoFileName(driverId, name)) {
      await _clearMetadata(driverId);
      return null;
    }
    final file = File(absolute);
    if (!await file.exists()) {
      await _clearMetadata(driverId);
      return null;
    }
    return file;
  }

  Future<void> _deleteRelativeIfOwned(
    Directory photos,
    String driverId,
    String relative,
  ) async {
    final absolute = p.normalize(p.join(photos.parent.path, relative));
    if (!_isInsidePhotos(photos, absolute)) return;
    final name = p.basename(absolute);
    if (!isOwnedDriverPhotoFileName(driverId, name)) return;
    await _deleteQuietly(File(absolute));
  }

  bool _isInsidePhotos(Directory photos, String absolutePath) {
    final root = p.normalize(photos.path);
    final candidate = p.normalize(absolutePath);
    return p.isWithin(root, candidate) || candidate == root;
  }

  Future<void> _clearMetadata(String driverId) async {
    final prefs = await preferences();
    await prefs.remove(driverPhotoPreferenceKey(driverId));
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  static Future<void> _defaultPromote(File temporary, File destination) async {
    try {
      await temporary.rename(destination.path);
    } on FileSystemException {
      await temporary.copy(destination.path);
      await temporary.delete();
    }
  }

  static String _defaultVersionToken() {
    final time = DateTime.now().toUtc().microsecondsSinceEpoch;
    final random = Random.secure().nextInt(1 << 32).toRadixString(16);
    return '${time}_$random';
  }
}
