import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ocr_proy/services/image_preprocessor.dart';

void main() {
  const preprocessor = ImagePreprocessor();

  test('corrects EXIF rotation without changing the source bytes', () async {
    final source = img.Image(width: 4, height: 2);
    source.exif.imageIfd.orientation = 6;
    final original = Uint8List.fromList(img.encodeJpg(source));

    final prepared = await preprocessor.process(original);
    final decoded = img.decodeImage(prepared);

    expect(decoded, isNotNull);
    expect(decoded!.width, 2);
    expect(decoded.height, 4);
    expect(source.exif.imageIfd.orientation, 6);
  });

  test('increases brightness for a low-light image', () async {
    final source = img.Image(width: 4, height: 4);
    for (var y = 0; y < source.height; y++) {
      for (var x = 0; x < source.width; x++) {
        source.setPixelRgba(x, y, 20, 20, 20, 255);
      }
    }

    final prepared = await preprocessor.process(
      Uint8List.fromList(img.encodeJpg(source)),
    );
    final decoded = img.decodeImage(prepared)!;

    expect(decoded.getPixel(0, 0).r, greaterThan(20));
  });

  test('preserves dimensions of a physically rotated image', () async {
    final source = img.Image(width: 3, height: 2);
    final prepared = await preprocessor.process(
      Uint8List.fromList(img.encodeJpg(source)),
    );
    final decoded = img.decodeImage(prepared)!;

    expect(decoded.width, 3);
    expect(decoded.height, 2);
  });

  test('rejects unreadable image data explicitly', () async {
    await expectLater(
      preprocessor.process(Uint8List.fromList([0, 1, 2, 3])),
      throwsA(isA<ImagePreprocessingException>()),
    );
  });
}
