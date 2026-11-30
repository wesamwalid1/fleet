import '../domain/driver_photo_repository.dart';
import 'local_driver_photo_repository.dart';

DriverPhotoRepository createDriverPhotoRepository() {
  return LocalDriverPhotoRepository();
}
