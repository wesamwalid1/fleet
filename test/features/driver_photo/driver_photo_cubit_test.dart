import 'dart:typed_data';

import 'package:driver_portal_app/features/driver_photo/presentation/driver_photo_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_driver_photo.dart';

Future<Uint8List?> _passThrough(Uint8List source) async => source;

Future<Uint8List?> _cancelCrop(Uint8List source) async => null;

void main() {
  test('load returns empty when no photo is stored', () async {
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: FakeDriverPhotoRepository(),
      picker: FakeDriverPhotoPicker(),
    );
    await cubit.load();
    expect(cubit.state.hasPhoto, isFalse);
    expect(cubit.state.loading, isFalse);
    await cubit.close();
  });

  test('take photo cancel leaves state unchanged', () async {
    final repo = FakeDriverPhotoRepository();
    final picker = FakeDriverPhotoPicker();
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: picker,
    );
    await cubit.load();
    final result = await cubit.takePhoto(crop: _passThrough);
    expect(result, DriverPhotoActionResult.cancelled);
    expect(cubit.state.hasPhoto, isFalse);
    expect(picker.takeCalls, 1);
    expect(repo.replaceCalls, 0);
    await cubit.close();
  });

  test('crop cancel does not persist', () async {
    final repo = FakeDriverPhotoRepository();
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes();
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: picker,
    );
    await cubit.load();
    final result = await cubit.chooseGallery(crop: _cancelCrop);
    expect(result, DriverPhotoActionResult.cancelled);
    expect(repo.replaceCalls, 0);
    expect(cubit.state.hasPhoto, isFalse);
    expect(cubit.state.saving, isFalse);
    await cubit.close();
  });

  test('successful replace updates state after crop confirm', () async {
    final repo = FakeDriverPhotoRepository();
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes();
    final cropped = testJpegBytes(red: 10, green: 200, blue: 10);
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: picker,
    );
    await cubit.load();
    final result = await cubit.takePhoto(crop: (_) async => cropped);
    expect(result, DriverPhotoActionResult.saved);
    expect(cubit.state.hasPhoto, isTrue);
    expect(repo.replaceCalls, 1);
    expect(repo.lastReplacedBytes, cropped);
    await cubit.close();
  });

  test('failed replace preserves the previous photo', () async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes()
      ..failReplace = true;
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes(red: 1);
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: picker,
    );
    await cubit.load();
    expect(cubit.state.hasPhoto, isTrue);
    final result = await cubit.chooseGallery(crop: _passThrough);
    expect(result, DriverPhotoActionResult.failed);
    expect(cubit.state.hasPhoto, isTrue);
    expect(cubit.state.saving, isFalse);
    await cubit.close();
  });

  test('crop error preserves the previous photo', () async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes(red: 1);
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: picker,
    );
    await cubit.load();
    final result = await cubit.takePhoto(
      crop: (_) async => throw StateError('crop failed'),
    );
    expect(result, DriverPhotoActionResult.failed);
    expect(cubit.state.hasPhoto, isTrue);
    expect(repo.replaceCalls, 0);
    expect(cubit.state.saving, isFalse);
    await cubit.close();
  });

  test('duplicate save while saving is cancelled', () async {
    final repo = FakeDriverPhotoRepository();
    final picker = FakeDriverPhotoPicker()..nextBytes = testJpegBytes();
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: picker,
    );
    await cubit.load();
    late DriverPhotoActionResult second;
    final first = cubit.takePhoto(
      crop: (bytes) async {
        second = await cubit.takePhoto(crop: _passThrough);
        return bytes;
      },
    );
    final firstResult = await first;
    expect(firstResult, DriverPhotoActionResult.saved);
    expect(second, DriverPhotoActionResult.cancelled);
    expect(repo.replaceCalls, 1);
    await cubit.close();
  });

  test('remove clears the photo', () async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: FakeDriverPhotoPicker(),
    );
    await cubit.load();
    final result = await cubit.removePhoto();
    expect(result, DriverPhotoActionResult.saved);
    expect(cubit.state.hasPhoto, isFalse);
    expect(repo.photos.containsKey('DR-001'), isFalse);
    await cubit.close();
  });

  test('failed remove preserves the previous photo', () async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes()
      ..failRemove = true;
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: FakeDriverPhotoPicker(),
    );
    await cubit.load();
    final result = await cubit.removePhoto();
    expect(result, DriverPhotoActionResult.failed);
    expect(cubit.state.hasPhoto, isTrue);
    await cubit.close();
  });

  test('picker failure does not clear an existing photo', () async {
    final repo = FakeDriverPhotoRepository()
      ..photos['DR-001'] = testJpegBytes();
    final picker = FakeDriverPhotoPicker()..throwOnPick = true;
    final cubit = DriverPhotoCubit(
      driverId: 'DR-001',
      repository: repo,
      picker: picker,
    );
    await cubit.load();
    final result = await cubit.takePhoto(crop: _passThrough);
    expect(result, DriverPhotoActionResult.failed);
    expect(cubit.state.hasPhoto, isTrue);
    await cubit.close();
  });
}
