import '../domain/driver_photo_repository.dart';
import 'noop_driver_photo_repository.dart';

DriverPhotoRepository createDriverPhotoRepository() {
  return const NoopDriverPhotoRepository();
}
