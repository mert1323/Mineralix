import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/models/mineral.dart';
import 'package:mineralix/models/physical_criteria.dart';
import 'package:mineralix/services/identification_engine.dart';
import 'package:mineralix/services/image_recognition_service.dart';
import 'package:mineralix/services/photo_service.dart';

class _StubVisionBackend implements ImageModelBackend {
  final List<VisualCandidate> results;

  _StubVisionBackend(this.results);

  @override
  Future<List<VisualCandidate>> predict(SelectedPhoto photo) async => results;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mineralix_engine_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  const catalog = [
    Mineral(
      id: 1,
      name: 'Quartz',
      nameTr: 'Kuvars',
      hardnessMin: 7.0,
      hardnessMax: 7.0,
      luster: 'Vitreous',
      colors: ['şeffaf', 'beyaz'],
      streak: 'beyaz',
      magneticBehavior: MagneticBehavior.nonMagnetic,
      verificationStatus: VerificationStatus.verified,
    ),
    Mineral(
      id: 2,
      name: 'Pyrite',
      nameTr: 'Pirit',
      hardnessMin: 6.0,
      hardnessMax: 6.5,
      luster: 'Metallic',
      colors: ['sarı', 'altın'],
      streak: 'siyah',
      magneticBehavior: MagneticBehavior.nonMagnetic,
      verificationStatus: VerificationStatus.verified,
    ),
  ];

  group('IdentificationEngine tests', () {
    test('Works offline with physical matching when visual model is not active',
        () async {
      final imgFile = File('${tempDir.path}/sample.jpg');
      await imgFile.writeAsBytes(List<int>.filled(128, 7));

      final engine = IdentificationEngine();
      final output = await engine.identify(
        imagePath: imgFile.path,
        catalogOverride: catalog,
        criteria: const PhysicalCriteria(
          hardnessTest: HardnessTestResult.scratchesGlass,
          luster: 'Vitreous',
          colors: ['beyaz'],
        ),
      );

      expect(output.imageResult.status, ImageRecognitionStatus.notConfigured);
      expect(output.imageResult.statusMessage,
          contains('Görsel analiz henüz etkin değil'));
      expect(output.results, isNotEmpty);
      expect(output.results.first.mineral.name, 'Quartz');
      expect(output.results.first.visualScore, isNull);
    });

    test('Merges matching visual and physical candidates cleanly', () async {
      final imgFile = File('${tempDir.path}/quartz.jpg');
      await imgFile.writeAsBytes(List<int>.filled(128, 9));

      final engine = IdentificationEngine(
        imageRecognitionService: ImageRecognitionService(
          backend: _StubVisionBackend(const [
            VisualCandidate(mineralName: 'Kuvars', confidence: 0.90),
          ]),
        ),
      );

      final output = await engine.identify(
        imagePath: imgFile.path,
        catalogOverride: catalog,
        criteria: const PhysicalCriteria(
          hardnessTest: HardnessTestResult.scratchesGlass,
          luster: 'Vitreous',
        ),
      );

      expect(output.imageResult.status, ImageRecognitionStatus.success);
      expect(output.results.first.mineral.name, 'Quartz');
      expect(output.results.first.visualScore, 90.0);
      expect(output.results.first.physicalScore, 100.0);
      expect(output.hasVisualPhysicalConflict, isFalse);
    });

    test('Flags conflict when visual candidate disagrees with physical tests',
        () async {
      final imgFile = File('${tempDir.path}/disagree.jpg');
      await imgFile.writeAsBytes(List<int>.filled(128, 9));

      final engine = IdentificationEngine(
        imageRecognitionService: ImageRecognitionService(
          backend: _StubVisionBackend(const [
            VisualCandidate(mineralName: 'Pyrite', confidence: 0.85),
          ]),
        ),
      );

      final output = await engine.identify(
        imagePath: imgFile.path,
        catalogOverride: catalog,
        criteria: const PhysicalCriteria(
          hardnessTest: HardnessTestResult.scratchesGlass,
          luster: 'Vitreous',
          colors: ['beyaz'],
        ),
      );

      expect(output.hasVisualPhysicalConflict, isTrue);
      expect(output.guidanceMessage,
          contains('Görsel analiz ile fiziksel özellikler'));
      final pyrite =
          output.results.firstWhere((r) => r.mineral.name == 'Pyrite');
      expect(pyrite.conflictingFeatures, isNotEmpty);
    });
  });
}
