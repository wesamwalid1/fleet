import 'dart:typed_data';

/// The signed-in driver's profile photo, as opaque display bytes.
///
/// Local storage keeps a JPEG. A future remote source can return the same
/// bytes (or an adapter that still yields [DriverPhoto]) without changing the
/// Profile or Home mark widgets.
class DriverPhoto {
  final Uint8List bytes;

  const DriverPhoto(this.bytes);
}
