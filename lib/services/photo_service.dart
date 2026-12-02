import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

enum PhotoSource { camera, gallery }

class PhotoValidationException implements Exception {
  final String message;

  const PhotoValidationException(this.message);

  @override
  String toString() => message;
}

class SelectedPhoto {
  final String path;
  final int sizeBytes;
  final String extension;

  const SelectedPhoto({
    required this.path,
    required this.sizeBytes,
    required this.extension,
  });
}

typedef PhotoPathPicker = Future<String?> Function(PhotoSource source);

/// Handles safe photo picking and strict file validation (format, size, existence).
class PhotoService {
  static const int maxFileSizeBytes = 10 * 1024 * 1024; // 10 MB
  static const Set<String> allowedExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.heic',
  };

  final ImagePicker _picker;
  final PhotoPathPicker? _customPicker;

  PhotoService({
    ImagePicker? picker,
    PhotoPathPicker? customPicker,
  })  : _picker = picker ?? ImagePicker(),
        _customPicker = customPicker;

  Future<SelectedPhoto?> pickAndValidate(PhotoSource source) async {
    try {
      final String? pickedPath;
      if (_customPicker != null) {
        pickedPath = await _customPicker!(source);
      } else {
        final xFile = await _picker.pickImage(
          source: source == PhotoSource.camera
              ? ImageSource.camera
              : ImageSource.gallery,
          imageQuality: 85,
          maxWidth: 1600,
          maxHeight: 1600,
        );
        pickedPath = xFile?.path;
      }

      if (pickedPath == null || pickedPath.trim().isEmpty) {
        return null;
      }

      return await validateFile(pickedPath);
    } on PhotoValidationException {
      rethrow;
    } catch (_) {
      throw const PhotoValidationException(
        'Fotoğraf seçilirken veya yüklenirken bir hata oluştu.',
      );
    }
  }

  Future<SelectedPhoto> validateFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const PhotoValidationException(
        'Seçilen fotoğraf dosyası bulunamadı.',
      );
    }

    final ext = p.extension(filePath).toLowerCase();
    if (!allowedExtensions.contains(ext)) {
      throw PhotoValidationException(
        'Desteklenmeyen dosya türü ($ext). Lütfen JPG, PNG, WEBP veya HEIC görseli seçin.',
      );
    }

    final sizeBytes = await file.length();
    if (sizeBytes <= 0) {
      throw const PhotoValidationException(
        'Seçilen fotoğraf dosyası boş veya bozuk.',
      );
    }

    if (sizeBytes > maxFileSizeBytes) {
      final mb = (sizeBytes / (1024 * 1024)).toStringAsFixed(1);
      throw PhotoValidationException(
        'Fotoğraf boyutu çok büyük ($mb MB). En fazla 10 MB boyutunda görsel yükleyebilirsiniz.',
      );
    }

    return SelectedPhoto(
      path: file.path,
      sizeBytes: sizeBytes,
      extension: ext,
    );
  }
}
