import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import '../models/ocr_models.dart';
import 'image_preprocessor.dart';

class OcrInputException implements Exception {
  const OcrInputException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OcrProcessingException implements Exception {
  const OcrProcessingException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OcrService {
  OcrService({
    TextRecognizer? recognizer,
    this.preprocessor = const ImagePreprocessor(),
  }) : _recognizer =
           recognizer ?? TextRecognizer(script: TextRecognitionScript.latin),
       _ownsRecognizer = recognizer == null;

  final TextRecognizer _recognizer;
  final bool _ownsRecognizer;
  final ImagePreprocessor preprocessor;
  bool _closed = false;

  Future<OcrResult> recognize(File imageFile) async {
    if (_closed) {
      throw const OcrProcessingException(
        'El servicio OCR ya fue cerrado. Crea una nueva instancia para continuar.',
      );
    }
    if (!await imageFile.exists()) {
      throw const OcrInputException('No se encontró el archivo de imagen.');
    }

    final originalBytes = await imageFile.readAsBytes();
    if (originalBytes.isEmpty) {
      throw const OcrInputException('La imagen está vacía.');
    }

    final processedBytes = await preprocessor.process(originalBytes);
    final decodedImage = img.decodeImage(processedBytes);
    if (decodedImage == null) {
      throw const OcrInputException('La imagen preparada no es legible.');
    }
    final tempDirectory = await getTemporaryDirectory();
    final preparedFile = File(
      '${tempDirectory.path}/ocr_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );

    try {
      await preparedFile.writeAsBytes(processedBytes, flush: true);
      final recognized = await _recognizer.processImage(
        InputImage.fromFilePath(preparedFile.path),
      );
      final blocks = recognized.blocks.map(_mapBlock).toList(growable: false);
      return OcrResult(
        text: recognized.text,
        blocks: blocks,
        imageWidth: decodedImage.width,
        imageHeight: decodedImage.height,
        status: recognized.text.trim().isEmpty
            ? OcrStatus.illegible
            : OcrStatus.recognized,
        processedAt: DateTime.now(),
      );
    } on PlatformException catch (error) {
      throw OcrProcessingException(
        'Google ML Kit no pudo procesar la imagen: ${error.message ?? error.code}',
      );
    } finally {
      if (await preparedFile.exists()) {
        await preparedFile.delete();
      }
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    if (_ownsRecognizer) await _recognizer.close();
  }

  OcrBlock _mapBlock(TextBlock block) => OcrBlock(
    text: block.text,
    boundingBox: _mapRect(block.boundingBox),
    recognizedLanguages: List.unmodifiable(block.recognizedLanguages),
    lines: List.unmodifiable(block.lines.map(_mapLine)),
  );

  OcrLine _mapLine(TextLine line) => OcrLine(
    text: line.text,
    boundingBox: _mapRect(line.boundingBox),
    confidence: line.confidence,
    elements: List.unmodifiable(line.elements.map(_mapElement)),
  );

  OcrElement _mapElement(TextElement element) => OcrElement(
    text: element.text,
    boundingBox: _mapRect(element.boundingBox),
  );

  OcrRect _mapRect(Rect rect) => OcrRect(
    left: rect.left,
    top: rect.top,
    width: rect.width,
    height: rect.height,
  );
}
