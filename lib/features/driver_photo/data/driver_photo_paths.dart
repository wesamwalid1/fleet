/// Relative directory under the application support folder.
const driverPhotosDirectoryName = 'driver_photos';

/// Preference key for the relative path of [driverId]'s photo.
String driverPhotoPreferenceKey(String driverId) =>
    'driver_photo_v1_relpath_$driverId';

/// Safe file stem for [driverId]. Keeps letters, digits, `.`, `_`, and `-`.
String driverPhotoFileStem(String driverId) {
  final buffer = StringBuffer();
  for (final unit in driverId.codeUnits) {
    final char = String.fromCharCode(unit);
    final allowed =
        (unit >= 48 && unit <= 57) ||
        (unit >= 65 && unit <= 90) ||
        (unit >= 97 && unit <= 122) ||
        char == '.' ||
        char == '_' ||
        char == '-';
    buffer.write(allowed ? char : '_');
  }
  final stem = buffer.toString();
  return stem.isEmpty ? 'driver' : stem;
}

/// Legacy relative path: `driver_photos/<stem>.jpg`.
String driverPhotoLegacyRelativePath(String driverId) =>
    '$driverPhotosDirectoryName/${driverPhotoFileStem(driverId)}.jpg';

/// Versioned relative path: `driver_photos/<stem>_<version>.jpg`.
String driverPhotoVersionedRelativePath(String driverId, String version) {
  final stem = driverPhotoFileStem(driverId);
  final safeVersion = _safeVersionToken(version);
  return '$driverPhotosDirectoryName/${stem}_$safeVersion.jpg';
}

/// Temporary write path for a versioned photo before promotion.
String driverPhotoTempRelativePath(String driverId, String version) {
  return '${driverPhotoVersionedRelativePath(driverId, version)}.tmp';
}

/// Whether [fileName] belongs to [driverId] (legacy, versioned, or temp).
bool isOwnedDriverPhotoFileName(String driverId, String fileName) {
  final stem = driverPhotoFileStem(driverId);
  if (fileName == '$stem.jpg') return true;
  if (fileName == '$stem.jpg.tmp') return true;
  final versioned = RegExp(
    '^${RegExp.escape(stem)}_[A-Za-z0-9._-]+\\.jpg(?:\\.tmp)?\$',
  );
  return versioned.hasMatch(fileName);
}

String _safeVersionToken(String version) {
  final buffer = StringBuffer();
  for (final unit in version.codeUnits) {
    final char = String.fromCharCode(unit);
    final allowed =
        (unit >= 48 && unit <= 57) ||
        (unit >= 65 && unit <= 90) ||
        (unit >= 97 && unit <= 122) ||
        char == '.' ||
        char == '_' ||
        char == '-';
    if (allowed) buffer.write(char);
  }
  final token = buffer.toString();
  return token.isEmpty ? 'v' : token;
}
