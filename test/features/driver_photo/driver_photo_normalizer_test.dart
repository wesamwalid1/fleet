import 'dart:typed_data';

import 'package:driver_portal_app/features/driver_photo/data/driver_photo_normalizer.dart';
import 'package:driver_portal_app/features/driver_photo/domain/driver_photo_exception.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  const normalizer = DriverPhotoNormalizer();

  test('PNG input becomes actual JPEG output', () {
    final png = img.Image(width: 32, height: 24);
    img.fill(png, color: img.ColorRgb8(10, 20, 30));
    final source = Uint8List.fromList(img.encodePng(png));
    expect(source[0], 0x89);

    final out = normalizer.normalizeToJpeg(source);
    expect(isJpegBytes(out), isTrue);
    expect(img.decodePng(out), isNull);
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 32);
    expect(decoded.height, 24);
  });

  test('JPEG input becomes normalized JPEG output', () {
    final jpeg = img.Image(width: 40, height: 30);
    img.fill(jpeg, color: img.ColorRgb8(200, 10, 10));
    final source = Uint8List.fromList(img.encodeJpg(jpeg, quality: 95));

    final out = normalizer.normalizeToJpeg(source);
    expect(isJpegBytes(out), isTrue);
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 40);
    expect(decoded.height, 30);
    expect(decoded.exif.isEmpty, isTrue);
  });

  test('orientation tag is applied to pixels', () {
    // 20x10 stored pixels: left red, right blue. Orientation 6 (90° CW)
    // must become a 10x20 upright image with red on top.
    final sourceImage = img.Image(width: 20, height: 10);
    for (final pixel in sourceImage) {
      if (pixel.x < 10) {
        pixel
          ..r = 220
          ..g = 20
          ..b = 20;
      } else {
        pixel
          ..r = 20
          ..g = 20
          ..b = 220;
      }
    }
    final plain = Uint8List.fromList(img.encodeJpg(sourceImage, quality: 95));
    final source = img.injectJpgExif(
      plain,
      img.ExifData()..imageIfd.orientation = 6,
    )!;
    // File still stores 20x10 SOF with an Orientation tag.
    expect(img.decodeJpgExif(source)!.imageIfd.orientation, 6);

    final out = normalizer.normalizeToJpeg(source);
    final baked = img.decodeJpg(out)!;
    expect(baked.width, 10);
    expect(baked.height, 20);
    expect(baked.exif.isEmpty, isTrue);
    expect(img.decodeJpgExif(out)?.imageIfd.hasOrientation ?? false, isFalse);

    final top = baked.getPixel(5, 1);
    final bottom = baked.getPixel(5, 18);
    expect(top.r, greaterThan(150));
    expect(top.b, lessThan(80));
    expect(bottom.b, greaterThan(150));
    expect(bottom.r, lessThan(80));
  });

  test('GPS and EXIF metadata are not retained', () {
    final sourceImage = img.Image(width: 16, height: 16);
    img.fill(sourceImage, color: img.ColorRgb8(40, 40, 40));
    final plain = Uint8List.fromList(img.encodeJpg(sourceImage, quality: 95));
    final exif = img.ExifData()..imageIfd['Make'] = 'TestCam';
    exif.gpsIfd.data[0x0001] = img.IfdValueAscii('N');
    exif.gpsIfd.data[0x0003] = img.IfdValueAscii('W');
    final source = img.injectJpgExif(plain, exif)!;
    final taggedExif = img.decodeJpgExif(source)!;
    expect(taggedExif.isEmpty, isFalse);
    expect(taggedExif.gpsIfd.isEmpty, isFalse);
    expect(String.fromCharCodes(source).contains('TestCam'), isTrue);

    final out = normalizer.normalizeToJpeg(source);
    final cleaned = img.decodeJpg(out)!;
    expect(cleaned.exif.isEmpty, isTrue);
    final outExif = img.decodeJpgExif(out);
    expect(outExif == null || outExif.isEmpty, isTrue);
    expect(String.fromCharCodes(out).contains('TestCam'), isFalse);
    expect(String.fromCharCodes(out).contains('Exif'), isFalse);
  });

  test('invalid input throws without producing JPEG', () {
    expect(
      () => normalizer.normalizeToJpeg(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<DriverPhotoException>()),
    );
  });

  test('output edges never exceed 1024', () {
    final large = img.Image(width: 2000, height: 1500);
    img.fill(large, color: img.ColorRgb8(8, 8, 8));
    final source = Uint8List.fromList(img.encodePng(large));

    final out = normalizer.normalizeToJpeg(source);
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, lessThanOrEqualTo(1024));
    expect(decoded.height, lessThanOrEqualTo(1024));
    expect(decoded.width, 1024);
    expect(decoded.height, 768);
  });
}
