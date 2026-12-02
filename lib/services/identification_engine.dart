import '../models/mineral.dart';
import '../models/physical_criteria.dart';
import '../repositories/mineral_repository.dart';
import 'image_recognition_service.dart';
import 'identification_result_merger.dart';
import 'physical_matcher.dart';

/// Unified identification engine combining image recognition and physical matching.
class IdentificationEngine {
  final PhysicalMatcher _physicalMatcher;
  final ImageRecognitionService _imageRecognitionService;
  final IdentificationResultMerger _resultMerger;
  final MineralRepository? _repository;

  IdentificationEngine({
    PhysicalMatcher? physicalMatcher,
    ImageRecognitionService? imageRecognitionService,
    IdentificationResultMerger? resultMerger,
    MineralRepository? repository,
  })  : _physicalMatcher = physicalMatcher ?? const PhysicalMatcher(),
        _imageRecognitionService =
            imageRecognitionService ?? ImageRecognitionService(),
        _resultMerger = resultMerger ?? const IdentificationResultMerger(),
        _repository = repository;

  Future<IdentificationOutput> identify({
    required PhysicalCriteria criteria,
    String? imagePath,
    List<Mineral>? catalogOverride,
  }) async {
    final List<Mineral> catalog;
    if (catalogOverride != null) {
      catalog = catalogOverride;
    } else if (_repository != null) {
      catalog = await _repository!.getAllMinerals();
    } else {
      catalog = const [];
    }

    final imageResult = await _imageRecognitionService.analyzeImage(imagePath);
    final physicalOutcome = _physicalMatcher.match(criteria, catalog);

    return _resultMerger.merge(
      physicalOutcome: physicalOutcome,
      imageResult: imageResult,
      catalog: catalog,
    );
  }
}
