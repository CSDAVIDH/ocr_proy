import 'dart:io';

import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

class DocumentImageService {
  DocumentImageService({ImagePicker? picker, ImageCropper? cropper})
    : _picker = picker ?? ImagePicker(),
      _cropper = cropper ?? ImageCropper();

  final ImagePicker _picker;
  final ImageCropper _cropper;

  Future<File?> takePhoto() async {
    final image = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
      imageQuality: 100,
      maxWidth: 3000,
    );
    return image == null ? null : File(image.path);
  }

  Future<File?> pickFromGallery() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 100,
      maxWidth: 3000,
    );
    return image == null ? null : File(image.path);
  }

  Future<File?> crop(File original) async {
    final cropped = await _cropper.cropImage(
      sourcePath: original.path,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 95,
      uiSettings: [
        AndroidUiSettings(toolbarTitle: 'Recortar orden'),
        IOSUiSettings(title: 'Recortar orden'),
      ],
    );
    return cropped == null ? null : File(cropped.path);
  }
}
