import '../domain/driver_photo_picker.dart';

/// Cancels every pick. Used on Web and in tests that omit a real picker.
class NoopDriverPhotoPicker implements DriverPhotoPicker {
  const NoopDriverPhotoPicker();

  @override
  Future<DriverPhotoPick?> takePhoto() async => null;

  @override
  Future<DriverPhotoPick?> chooseGallery() async => null;
}
