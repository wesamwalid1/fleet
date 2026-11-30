import 'dart:io';
import 'dart:typed_data';

import 'package:driver_portal_app/features/driver_photo/data/driver_photo_normalizer.dart';
import 'package:driver_portal_app/features/driver_photo/data/driver_photo_paths.dart';
import 'package:driver_portal_app/features/driver_photo/data/local_driver_photo_data_source.dart';
import 'package:driver_portal_app/features/driver_photo/data/local_driver_photo_repository.dart';
import 'package:driver_portal_app/features/driver_photo/domain/driver_photo_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_driver_photo.dart';

void main() {
  late Directory root;
  late LocalDriverPhotoDataSource store;
  late LocalDriverPhotoRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('driver_photos_test_');
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'v1',
    );
    repository = LocalDriverPhotoRepository(store: store);
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  Directory photosDir() =>
      Directory(p.join(root.path, driverPhotosDirectoryName));

  Future<File> writeTempImage(Uint8List bytes, {String name = 'source.bin'}) async {
    final file = File(p.join(root.path, name));
    await file.writeAsBytes(bytes);
    return file;
  }

  test('no saved photo returns empty', () async {
    expect(await repository.load('DR-001'), isNull);
  });

  test('PNG source is stored as JPEG under a versioned path', () async {
    final png = img.Image(width: 12, height: 12);
    img.fill(png, color: img.ColorRgb8(12, 34, 56));
    final source = await writeTempImage(
      Uint8List.fromList(img.encodePng(png)),
      name: 'in.png',
    );
    await repository.replaceFromTemporaryFile('DR-001', source.path);

    final prefs = await SharedPreferences.getInstance();
    final relative = prefs.getString(driverPhotoPreferenceKey('DR-001'));
    expect(relative, driverPhotoVersionedRelativePath('DR-001', 'v1'));
    final stored = File(p.join(root.path, relative!));
    expect(await stored.exists(), isTrue);
    expect(isJpegBytes(await stored.readAsBytes()), isTrue);
    expect(await repository.load('DR-001'), isNotNull);
  });

  test('save and reload after repository recreation', () async {
    final source = await writeTempImage(testJpegBytes());
    await repository.replaceFromTemporaryFile('DR-001', source.path);

    final again = LocalDriverPhotoRepository(
      store: LocalDriverPhotoDataSource(
        supportDirectory: () async => root,
        preferences: SharedPreferences.getInstance,
      ),
    );
    final loaded = await again.load('DR-001');
    expect(loaded, isNotNull);
    expect(isJpegBytes(loaded!.bytes), isTrue);
  });

  test('different driver ids load different files', () async {
    final first = await writeTempImage(testJpegBytes(red: 10), name: 'a.jpg');
    final second = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'b.jpg',
    );
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'a',
    );
    repository = LocalDriverPhotoRepository(store: store);
    await repository.replaceFromTemporaryFile('DR-001', first.path);
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'b',
    );
    repository = LocalDriverPhotoRepository(store: store);
    await repository.replaceFromTemporaryFile('DR-002', second.path);

    final one = await repository.load('DR-001');
    final two = await repository.load('DR-002');
    expect(one!.bytes, isNot(equals(two!.bytes)));
  });

  test('replacing one driver does not change another', () async {
    var token = 0;
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 't${token++}',
    );
    repository = LocalDriverPhotoRepository(store: store);
    final first = await writeTempImage(testJpegBytes(red: 10), name: 'a.jpg');
    final second = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'b.jpg',
    );
    final replacement = await writeTempImage(
      testJpegBytes(red: 50, green: 200),
      name: 'c.jpg',
    );
    await repository.replaceFromTemporaryFile('DR-001', first.path);
    await repository.replaceFromTemporaryFile('DR-002', second.path);
    final before = await repository.load('DR-002');
    await repository.replaceFromTemporaryFile('DR-001', replacement.path);
    final after = await repository.load('DR-002');
    expect(after!.bytes, before!.bytes);
  });

  test('removing one driver does not change another', () async {
    var token = 0;
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'r${token++}',
    );
    repository = LocalDriverPhotoRepository(store: store);
    final first = await writeTempImage(testJpegBytes(red: 10), name: 'a.jpg');
    final second = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'b.jpg',
    );
    await repository.replaceFromTemporaryFile('DR-001', first.path);
    await repository.replaceFromTemporaryFile('DR-002', second.path);
    await repository.remove('DR-001');
    expect(await repository.load('DR-001'), isNull);
    expect(await repository.load('DR-002'), isNotNull);
  });

  test('session reset does not delete saved photos', () async {
    final source = await writeTempImage(testJpegBytes());
    await repository.replaceFromTemporaryFile('DR-001', source.path);
    final nextSession = LocalDriverPhotoRepository(
      store: LocalDriverPhotoDataSource(
        supportDirectory: () async => root,
        preferences: SharedPreferences.getInstance,
      ),
    );
    expect(await nextSession.load('DR-001'), isNotNull);
  });

  test('missing file clears stale metadata', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      driverPhotoPreferenceKey('DR-001'),
      driverPhotoVersionedRelativePath('DR-001', 'missing'),
    );
    expect(await repository.load('DR-001'), isNull);
    expect(prefs.getString(driverPhotoPreferenceKey('DR-001')), isNull);
  });

  test('path outside photo directory is rejected', () async {
    final outside = File(p.join(root.path, 'outside.jpg'));
    await outside.writeAsBytes(testJpegBytes());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(driverPhotoPreferenceKey('DR-001'), '../outside.jpg');
    expect(await repository.load('DR-001'), isNull);
    expect(prefs.getString(driverPhotoPreferenceKey('DR-001')), isNull);
  });

  test('corrupt input does not replace the previous photo', () async {
    final good = await writeTempImage(testJpegBytes(red: 10), name: 'good.jpg');
    final bad = await writeTempImage(
      Uint8List.fromList(const [1, 2, 3, 4]),
      name: 'bad.jpg',
    );
    await repository.replaceFromTemporaryFile('DR-001', good.path);
    final before = await repository.load('DR-001');
    await expectLater(
      repository.replaceFromTemporaryFile('DR-001', bad.path),
      throwsA(isA<DriverPhotoException>()),
    );
    final after = await repository.load('DR-001');
    expect(after!.bytes, before!.bytes);
  });

  test('missing temporary file preserves the previous photo', () async {
    final good = await writeTempImage(testJpegBytes(red: 10), name: 'good.jpg');
    await repository.replaceFromTemporaryFile('DR-001', good.path);
    final before = await repository.load('DR-001');
    await expectLater(
      repository.replaceFromTemporaryFile(
        'DR-001',
        p.join(root.path, 'missing.jpg'),
      ),
      throwsA(isA<DriverPhotoException>()),
    );
    final after = await repository.load('DR-001');
    expect(after!.bytes, before!.bytes);
  });

  test('successful replacement updates metadata and removes old version', () async {
    var token = 0;
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 's${token++}',
    );
    repository = LocalDriverPhotoRepository(store: store);
    final first = await writeTempImage(testJpegBytes(red: 10), name: 'a.jpg');
    final second = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'b.jpg',
    );
    await repository.replaceFromTemporaryFile('DR-001', first.path);
    final prefs = await SharedPreferences.getInstance();
    final firstRelative = prefs.getString(driverPhotoPreferenceKey('DR-001'))!;
    await repository.replaceFromTemporaryFile('DR-001', second.path);
    final secondRelative = prefs.getString(driverPhotoPreferenceKey('DR-001'))!;
    expect(secondRelative, isNot(firstRelative));
    expect(await File(p.join(root.path, firstRelative)).exists(), isFalse);
    expect(await File(p.join(root.path, secondRelative)).exists(), isTrue);
  });

  test('failure writing temporary file preserves previous photo', () async {
    final good = await writeTempImage(testJpegBytes(red: 10), name: 'good.jpg');
    await repository.replaceFromTemporaryFile('DR-001', good.path);
    final before = await repository.load('DR-001');
    expect(before, isNotNull);

    final photos = photosDir();
    await photos.create(recursive: true);
    // Block the next version's temp path so writeAsBytes fails.
    final blocking = Directory(
      p.join(root.path, driverPhotoTempRelativePath('DR-001', 'write-fail')),
    );
    await blocking.create(recursive: true);

    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'write-fail',
    );
    repository = LocalDriverPhotoRepository(store: store);
    final next = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'next.jpg',
    );
    await expectLater(
      repository.replaceFromTemporaryFile('DR-001', next.path),
      throwsA(isA<DriverPhotoException>()),
    );
    final after = await repository.load('DR-001');
    expect(after!.bytes, before!.bytes);
  });

  test('failure validating temporary file preserves previous photo', () async {
    final good = await writeTempImage(testJpegBytes(red: 10), name: 'good.jpg');
    await repository.replaceFromTemporaryFile('DR-001', good.path);
    final before = await repository.load('DR-001');
    expect(before, isNotNull);

    final invalidJpegStore = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'bad',
    );
    await expectLater(
      invalidJpegStore.writeJpegBytes(
        'DR-001',
        Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0x00]),
      ),
      throwsA(isA<DriverPhotoException>()),
    );
    final after = await repository.load('DR-001');
    expect(after!.bytes, before!.bytes);
  });

  test('failure promoting temporary file preserves previous photo', () async {
    final good = await writeTempImage(testJpegBytes(red: 10), name: 'good.jpg');
    await repository.replaceFromTemporaryFile('DR-001', good.path);
    final before = await repository.load('DR-001');
    final prefs = await SharedPreferences.getInstance();
    final previousRelative = prefs.getString(
      driverPhotoPreferenceKey('DR-001'),
    );

    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'promote-fail',
      promoteFile: (temporary, destination) async {
        throw const FileSystemException('promote blocked');
      },
    );
    repository = LocalDriverPhotoRepository(store: store);
    final next = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'next.jpg',
    );
    await expectLater(
      repository.replaceFromTemporaryFile('DR-001', next.path),
      throwsA(isA<DriverPhotoException>()),
    );
    expect(
      prefs.getString(driverPhotoPreferenceKey('DR-001')),
      previousRelative,
    );
    final after = await repository.load('DR-001');
    expect(after!.bytes, before!.bytes);
    expect(
      await File(
        p.join(
          root.path,
          driverPhotoVersionedRelativePath('DR-001', 'promote-fail'),
        ),
      ).exists(),
      isFalse,
    );
  });

  test('failure updating metadata preserves previous photo and cleans new file', () async {
    final good = await writeTempImage(testJpegBytes(red: 10), name: 'good.jpg');
    await repository.replaceFromTemporaryFile('DR-001', good.path);
    final before = await repository.load('DR-001');
    final prefs = await SharedPreferences.getInstance();
    final previousRelative = prefs.getString(
      driverPhotoPreferenceKey('DR-001'),
    )!;

    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'meta-fail',
      writeMetadata: (prefs, key, value) async => false,
    );
    repository = LocalDriverPhotoRepository(store: store);
    final next = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'next.jpg',
    );
    await expectLater(
      repository.replaceFromTemporaryFile('DR-001', next.path),
      throwsA(isA<DriverPhotoException>()),
    );
    expect(
      prefs.getString(driverPhotoPreferenceKey('DR-001')),
      previousRelative,
    );
    expect(await File(p.join(root.path, previousRelative)).exists(), isTrue);
    expect(
      await File(
        p.join(
          root.path,
          driverPhotoVersionedRelativePath('DR-001', 'meta-fail'),
        ),
      ).exists(),
      isFalse,
    );
    final after = await repository.load('DR-001');
    expect(after!.bytes, before!.bytes);
  });

  test('startup cleanup removes orphan tmp files', () async {
    final source = await writeTempImage(testJpegBytes());
    await repository.replaceFromTemporaryFile('DR-001', source.path);
    final orphan = File(
      p.join(root.path, driverPhotoTempRelativePath('DR-001', 'orphan')),
    );
    await orphan.parent.create(recursive: true);
    await orphan.writeAsBytes(testJpegBytes(red: 1));
    expect(await orphan.exists(), isTrue);

    await repository.load('DR-001');
    expect(await orphan.exists(), isFalse);
    expect(await repository.load('DR-001'), isNotNull);
  });

  test('cleanup removes unreferenced old versions but keeps referenced photo', () async {
    var token = 0;
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'c${token++}',
    );
    repository = LocalDriverPhotoRepository(store: store);
    final first = await writeTempImage(testJpegBytes(red: 10), name: 'a.jpg');
    await repository.replaceFromTemporaryFile('DR-001', first.path);
    final prefs = await SharedPreferences.getInstance();
    final liveRelative = prefs.getString(driverPhotoPreferenceKey('DR-001'))!;

    final stale = File(
      p.join(root.path, driverPhotoVersionedRelativePath('DR-001', 'stale')),
    );
    await stale.writeAsBytes(testJpegBytes(red: 99));
    await store.cleanupOrphans('DR-001');

    expect(await stale.exists(), isFalse);
    expect(await File(p.join(root.path, liveRelative)).exists(), isTrue);
    expect(await repository.load('DR-001'), isNotNull);
  });

  test('cleanup never deletes another driver file', () async {
    var token = 0;
    store = LocalDriverPhotoDataSource(
      supportDirectory: () async => root,
      preferences: SharedPreferences.getInstance,
      versionToken: () => 'd${token++}',
    );
    repository = LocalDriverPhotoRepository(store: store);
    final first = await writeTempImage(testJpegBytes(red: 10), name: 'a.jpg');
    final second = await writeTempImage(
      testJpegBytes(red: 200),
      name: 'b.jpg',
    );
    await repository.replaceFromTemporaryFile('DR-001', first.path);
    await repository.replaceFromTemporaryFile('DR-002', second.path);

    final orphan = File(
      p.join(root.path, driverPhotoTempRelativePath('DR-001', 'x')),
    );
    await orphan.writeAsBytes(testJpegBytes(red: 1));
    await store.cleanupOrphans('DR-001');

    expect(await orphan.exists(), isFalse);
    expect(await repository.load('DR-002'), isNotNull);
  });
}
