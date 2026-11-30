import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../domain/driver_photo_exception.dart';

/// Max edge length for stored profile photos.
const driverPhotoMaxEdge = 1024;

/// JPEG quality for stored profile photos.
const driverPhotoJpegQuality = 85;

/// Decodes, orientation-bakes, resizes, and re-encodes profile photo bytes.
///
/// Uses the existing `image` package (promoted from a test dependency) so the
/// app owns pixel orientation and JPEG encoding without copying source EXIF.
///
/// HEIC/HEIF: `package:image` does not decode HEIC. When the platform picker
/// still hands the app HEIC bytes (uncommon when max dimension is set, because
/// iOS/Android often convert during resize), [normalizeToJpeg] throws
/// [DriverPhotoException] and the previous photo is preserved. The UI keeps
/// the existing localized failure snackbar.
class DriverPhotoNormalizer {
  const DriverPhotoNormalizer();

  /// Returns JPEG bytes with no EXIF/GPS, max edge [driverPhotoMaxEdge].
  Uint8List normalizeToJpeg(Uint8List source) {
    if (source.isEmpty) throw const DriverPhotoException();

    final decoded = img.decodeImage(source);
    if (decoded == null) {
      // Includes unsupported HEIC/HEIF and other undecodable formats.
      throw const DriverPhotoException();
    }

    // decodeImage already applies JPEG EXIF orientation to pixels for JPEG
    // inputs. bakeOrientation covers formats that still carry an Orientation
    // tag on the decoded Image (and is a no-op when already upright).
    var image = img.bakeOrientation(decoded);
    image.exif.clear();
    image.iccProfile = null;

    if (image.width > driverPhotoMaxEdge || image.height > driverPhotoMaxEdge) {
      if (image.width >= image.height) {
        image = img.copyResize(image, width: driverPhotoMaxEdge);
      } else {
        image = img.copyResize(image, height: driverPhotoMaxEdge);
      }
      image.exif.clear();
      image.iccProfile = null;
    }

    final encoded = Uint8List.fromList(
      img.encodeJpg(image, quality: driverPhotoJpegQuality),
    );
    if (!isJpegBytes(encoded)) {
      throw const DriverPhotoException();
    }

    final img.Image verified;
    try {
      final decodedJpeg = img.decodeJpg(encoded);
      if (decodedJpeg == null) throw const DriverPhotoException();
      verified = decodedJpeg;
    } catch (_) {
      throw const DriverPhotoException();
    }
    if (verified.width > driverPhotoMaxEdge ||
        verified.height > driverPhotoMaxEdge) {
      throw const DriverPhotoException();
    }
    if (!verified.exif.isEmpty) {
      throw const DriverPhotoException();
    }
    if (img.decodeJpgExif(encoded)?.isEmpty == false) {
      throw const DriverPhotoException();
    }
    return encoded;
  }
}

/// True when [bytes] start with a JPEG SOI marker and decode as JPEG.
bool isJpegBytes(Uint8List bytes) {
  if (bytes.length < 3) return false;
  if (bytes[0] != 0xFF || bytes[1] != 0xD8 || bytes[2] != 0xFF) {
    return false;
  }
  try {
    return img.decodeJpg(bytes) != null;
  } catch (_) {
    return false;
  }
}
