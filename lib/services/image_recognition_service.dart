import 'dart:async';
import 'dart:io';
import 'photo_service.dart';

enum ImageRecognitionStatus {
  notConfigured,
  success,
  invalidImage,
  offline,
  serviceError,
}

class VisualCandidate {
  final String mineralName;
  final double confidence;
  final String? notes;

  const VisualCandidate({
    required this.mineralName,
    required this.confidence,
    this.notes,
  });
}

class ImageRecognitionResult {
  final ImageRecognitionStatus status;
  final List<VisualCandidate> candidates;
  final String statusMessage;
  final String? analyzedImagePath;

  const ImageRecognitionResult({
    required this.status,
    required this.statusMessage,
    this.candidates = const [],
    this.analyzedImagePath,
  });

  bool get isEnabled => status != ImageRecognitionStatus.notConfigured;
}

/// Abstract backend interface for future TFLite or remote ML vision models.
abstract class ImageModelBackend {
  Future<List<VisualCandidate>> predict(SelectedPhoto photo);
}

/// Visual analysis service architecture.
/// Never generates fake AI results when no real ML model or API is configured.
class ImageRecognitionService {
  final PhotoService _photoService;
  final ImageModelBackend? _backend;

  ImageRecognitionService({
    PhotoService? photoService,
    ImageModelBackend? backend,
  })  : _photoService = photoService ?? PhotoService(),
        _backend = backend;

  bool get isModelAvailable => _backend != null;

  Future<ImageRecognitionResult> analyzeImage(String? imagePath) async {
    if (imagePath == null || imagePath.trim().isEmpty) {
      return ImageRecognitionResult(
        status: _backend == null
            ? ImageRecognitionStatus.notConfigured
            : ImageRecognitionStatus.invalidImage,
        statusMessage: _backend == null
            ? 'Görsel analiz henüz etkin değil. Şu an yalnızca fiziksel özellikler değerlendiriliyor.'
            : 'Analiz edilecek bir fotoğraf seçilmedi.',
      );
    }

    final SelectedPhoto validated;
    try {
      validated = await _photoService.validateFile(imagePath);
    } on PhotoValidationException catch (e) {
      return ImageRecognitionResult(
        status: ImageRecognitionStatus.invalidImage,
        statusMessage: e.message,
      );
    }

    final backend = _backend;
    if (backend == null) {
      return ImageRecognitionResult(
        status: ImageRecognitionStatus.notConfigured,
        analyzedImagePath: validated.path,
        statusMessage:
            'Görsel analiz henüz etkin değil. Fotoğrafınız kaydedildi; adaylar şu an yalnızca girdiğiniz fiziksel özelliklere göre hesaplanıyor.',
      );
    }

    try {
      final predictions = await backend.predict(validated);
      return ImageRecognitionResult(
        status: ImageRecognitionStatus.success,
        candidates: predictions,
        analyzedImagePath: validated.path,
        statusMessage: predictions.isEmpty
            ? 'Görsel analizden belirgin bir aday üretilemedi.'
            : 'Görsel analiz ${predictions.length} aday döndürdü.',
      );
    } on SocketException {
      return ImageRecognitionResult(
        status: ImageRecognitionStatus.offline,
        analyzedImagePath: validated.path,
        statusMessage:
            'Uzak görsel analiz servisine internet bağlantısı olmadan ulaşılamadı. Fiziksel özellik sonuçları gösteriliyor.',
      );
    } on TimeoutException {
      return ImageRecognitionResult(
        status: ImageRecognitionStatus.serviceError,
        analyzedImagePath: validated.path,
        statusMessage:
            'Görsel analiz servisi zaman aşımına uğradı. Fiziksel özellik sonuçları gösteriliyor.',
      );
    } catch (_) {
      return ImageRecognitionResult(
        status: ImageRecognitionStatus.serviceError,
        analyzedImagePath: validated.path,
        statusMessage:
            'Görsel analiz servisi şu an yanıt veremiyor. Fiziksel özellik sonuçları gösteriliyor.',
      );
    }
  }
}
