import 'dart:typed_data';

import 'package:image/image.dart' as img;

class ImagePreprocessingException implements Exception {
  const ImagePreprocessingException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ImagePreprocessor {
  const ImagePreprocessor();

  Future<Uint8List> process(Uint8List originalBytes) async {
    final decoded = img.decodeImage(originalBytes);
    if (decoded == null) {
      throw const ImagePreprocessingException(
        'No se pudo decodificar la imagen. Selecciona otra foto o vuelve a tomarla.',
      );
    }

    final oriented = img.bakeOrientation(decoded);
    final averageLuminance = _averageLuminance(oriented);
    final adjusted = img.adjustColor(
      oriented,
      brightness: averageLuminance < 105 ? 1.35 : 1,
      contrast: averageLuminance < 105 ? 0.95 : 1.05,
    );
    return Uint8List.fromList(img.encodeJpg(adjusted, quality: 92));
  }

  double _averageLuminance(img.Image image) {
    final pixelCount = image.width * image.height;
    final step = (pixelCount ~/ 20000).clamp(1, pixelCount);
    var luminance = 0.0;
    var samples = 0;

    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final index = y * image.width + x;
        if (index % step != 0) continue;
        final pixel = image.getPixel(x, y);
        luminance += pixel.r * 0.299 + pixel.g * 0.587 + pixel.b * 0.114;
        samples++;
      }
    }

    return samples == 0 ? 0 : luminance / samples;
  }
}
