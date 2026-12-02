import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/services/image_recognition_service.dart';
import 'package:mineralix/services/photo_service.dart';

class _FakeBackend implements ImageModelBackend {
  final Future<List<VisualCandidate>> Function(SelectedPhoto) onPredict;

  _FakeBackend(this.onPredict);

  @override
  Future<List<VisualCandidate>> predict(SelectedPhoto photo) =>
      onPredict(photo);
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mineralix_photo_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PhotoService and ImageRecognitionService tests', () {
    test('Photo selection validates valid image file', () async {
      final imgFile = File('${tempDir.path}/sample.jpg');
      await imgFile.writeAsBytes(List<int>.filled(256, 1));

      final photoService = PhotoService(
        customPicker: (_) async => imgFile.path,
      );

      final picked = await photoService.pickAndValidate(PhotoSource.gallery);
      expect(picked, isNotNull);
      expect(picked!.path, imgFile.path);
      expect(picked.extension, '.jpg');
      expect(picked.sizeBytes, 256);
    });

    test('Invalid file format, empty file, or missing file is rejected',
        () async {
      final textFile = File('${tempDir.path}/notes.txt');
      await textFile.writeAsString('not an image');

      final emptyImg = File('${tempDir.path}/empty.png');
      await emptyImg.writeAsBytes(const []);

      final service = ImageRecognitionService();

      final txtResult = await service.analyzeImage(textFile.path);
      expect(txtResult.status, ImageRecognitionStatus.invalidImage);
      expect(txtResult.candidates, isEmpty);

      final emptyResult = await service.analyzeImage(emptyImg.path);
      expect(emptyResult.status, ImageRecognitionStatus.invalidImage);
      expect(emptyResult.candidates, isEmpty);

      final missingResult =
          await service.analyzeImage('${tempDir.path}/none.jpg');
      expect(missingResult.status, ImageRecognitionStatus.invalidImage);
      expect(missingResult.candidates, isEmpty);
    });

    test('Oversized file (> 10 MB) is rejected cleanly', () async {
      final bigFile = File('${tempDir.path}/huge.jpg');
      await bigFile.writeAsBytes(
        List<int>.filled(PhotoService.maxFileSizeBytes + 1024, 0),
      );

      final service = ImageRecognitionService();
      final result = await service.analyzeImage(bigFile.path);

      expect(result.status, ImageRecognitionStatus.invalidImage);
      expect(result.statusMessage, contains('10 MB'));
      expect(result.candidates, isEmpty);
    });

    test('Service error from backend returns serviceError without fake results',
        () async {
      final imgFile = File('${tempDir.path}/rock.png');
      await imgFile.writeAsBytes(List<int>.filled(512, 2));

      final service = ImageRecognitionService(
        backend: _FakeBackend((_) async => throw Exception('Model error')),
      );

      final result = await service.analyzeImage(imgFile.path);
      expect(result.status, ImageRecognitionStatus.serviceError);
      expect(result.candidates, isEmpty);
    });

    test(
        'When no ML model exists, returns notConfigured with explicit status message',
        () async {
      final imgFile = File('${tempDir.path}/quartz.jpg');
      await imgFile.writeAsBytes(List<int>.filled(512, 3));

      final service = ImageRecognitionService();
      final result = await service.analyzeImage(imgFile.path);

      expect(service.isModelAvailable, isFalse);
      expect(result.status, ImageRecognitionStatus.notConfigured);
      expect(result.statusMessage, contains('Görsel analiz henüz etkin değil'));
      expect(result.candidates, isEmpty);
    });
  });
}
