import '../models/mineral.dart';
import 'image_recognition_service.dart';
import 'physical_matcher.dart';

class IdentificationOutput {
  final List<IdentifyResult> results;
  final ImageRecognitionResult imageResult;
  final bool isInsufficientInput;
  final String? guidanceMessage;
  final String? nextRecommendedTest;
  final bool hasVisualPhysicalConflict;

  const IdentificationOutput({
    required this.results,
    required this.imageResult,
    required this.isInsufficientInput,
    this.guidanceMessage,
    this.nextRecommendedTest,
    this.hasVisualPhysicalConflict = false,
  });
}

/// Merges physical matching candidates with visual recognition candidates
/// and highlights agreements or conflicts transparently.
class IdentificationResultMerger {
  static const int defaultMaxResults = 5;

  const IdentificationResultMerger();

  IdentificationOutput merge({
    required PhysicalMatchOutcome physicalOutcome,
    required ImageRecognitionResult imageResult,
    required List<Mineral> catalog,
    int maxResults = defaultMaxResults,
  }) {
    final hasVisualCandidates =
        imageResult.status == ImageRecognitionStatus.success &&
            imageResult.candidates.isNotEmpty;

    if (!hasVisualCandidates) {
      return IdentificationOutput(
        results: physicalOutcome.candidates.take(maxResults).toList(),
        imageResult: imageResult,
        isInsufficientInput: physicalOutcome.isInsufficientInput,
        guidanceMessage: physicalOutcome.guidanceMessage,
        nextRecommendedTest: physicalOutcome.nextRecommendedTest,
      );
    }

    final physicalById = <int, IdentifyResult>{
      for (final r in physicalOutcome.candidates) r.mineral.id: r,
    };

    final visualById = <int, (Mineral, double, String?)>{};
    for (final candidate in imageResult.candidates) {
      final matchedMineral = _findInCatalog(candidate.mineralName, catalog);
      if (matchedMineral == null) continue;
      final score = (candidate.confidence.clamp(0.0, 1.0)) * 100.0;
      final existing = visualById[matchedMineral.id];
      if (existing == null || score > existing.$2) {
        visualById[matchedMineral.id] =
            (matchedMineral, score, candidate.notes);
      }
    }

    final merged = <IdentifyResult>[];
    bool anyConflict = false;
    final allIds = {...physicalById.keys, ...visualById.keys};

    for (final id in allIds) {
      final p = physicalById[id];
      final v = visualById[id];

      if (p != null && v != null) {
        final vScore = double.parse(v.$2.toStringAsFixed(1));
        final pScore = p.physicalScore ?? p.matchScore;
        final combined = double.parse(
          ((pScore * 0.65) + (vScore * 0.35))
              .clamp(0.0, 100.0)
              .toStringAsFixed(1),
        );

        final matched = List<String>.from(p.matchedFeatures)
          ..add(
              'Görsel analiz de bu adayı destekliyor (puan: ${vScore.round()})');
        final conflicts = List<String>.from(p.conflictingFeatures);

        if (p.conflictingFeatures.isNotEmpty && vScore >= 60) {
          anyConflict = true;
          conflicts.add(
            'Görsel analiz yüksek puan verse de fiziksel gözlemlerle çelişki bulunuyor.',
          );
        }

        merged.add(
          IdentifyResult(
            mineral: p.mineral,
            matchScore: combined,
            physicalScore: pScore,
            visualScore: vScore,
            matchedFeatures: matched,
            conflictingFeatures: conflicts,
            missingInformation: p.missingInformation,
            nextSuggestedTest: p.nextSuggestedTest,
          ),
        );
      } else if (p != null) {
        final conflicts = List<String>.from(p.conflictingFeatures);
        if (visualById.isNotEmpty) {
          final topVisual = visualById.values.reduce(
            (a, b) => a.$2 >= b.$2 ? a : b,
          );
          if (topVisual.$2 >= 65 && (p.physicalScore ?? p.matchScore) >= 65) {
            anyConflict = true;
            conflicts.add(
              'Görsel analiz farklı bir aday (${topVisual.$1.displayName}) öne sürdü; ek fiziksel testle doğrulayın.',
            );
          }
        }
        merged.add(
          IdentifyResult(
            mineral: p.mineral,
            matchScore: p.matchScore,
            physicalScore: p.physicalScore ?? p.matchScore,
            matchedFeatures: p.matchedFeatures,
            conflictingFeatures: conflicts,
            missingInformation: p.missingInformation,
            nextSuggestedTest: p.nextSuggestedTest,
          ),
        );
      } else if (v != null) {
        final vScore = double.parse(v.$2.toStringAsFixed(1));
        final hasPhysicalInput = physicalOutcome.candidates.isNotEmpty ||
            physicalOutcome.isInsufficientInput == false;
        final conflicts = <String>[];
        if (physicalById.isNotEmpty) {
          anyConflict = true;
          conflicts.add(
            'Görsel analiz tarafından önerildi ancak fiziksel test puanı düşük veya çelişkili.',
          );
        }

        merged.add(
          IdentifyResult(
            mineral: v.$1,
            matchScore: hasPhysicalInput
                ? double.parse((vScore * 0.45).toStringAsFixed(1))
                : vScore,
            visualScore: vScore,
            matchedFeatures: [
              'Görsel analiz adayı (puan: ${vScore.round()})',
              if (v.$3 != null) v.$3!,
            ],
            conflictingFeatures: conflicts,
            missingInformation: const [
              'Fiziksel testlerle henüz doğrulanmadı',
            ],
            nextSuggestedTest:
                'Sertlik, parlaklık ve çizgi rengi testi ile görsel sonucu doğrulayın.',
          ),
        );
      }
    }

    merged.sort((a, b) => b.matchScore.compareTo(a.matchScore));
    final top = merged.take(maxResults).toList();

    final insufficient =
        physicalOutcome.isInsufficientInput && visualById.isEmpty;
    String? guidance = physicalOutcome.guidanceMessage;
    if (anyConflict) {
      guidance =
          'Görsel analiz ile fiziksel özellikler arasında farklar tespit edildi. Karar vermeden önce önerilen ek testi uygulayın.';
    }

    return IdentificationOutput(
      results: top,
      imageResult: imageResult,
      isInsufficientInput: insufficient,
      guidanceMessage: guidance,
      nextRecommendedTest: physicalOutcome.nextRecommendedTest,
      hasVisualPhysicalConflict: anyConflict,
    );
  }

  Mineral? _findInCatalog(String rawName, List<Mineral> catalog) {
    final target = _normalize(rawName);
    for (final item in catalog) {
      if (_normalize(item.name) == target ||
          (item.nameTr != null && _normalize(item.nameTr!) == target) ||
          item.alternativeNames.any((a) => _normalize(a) == target)) {
        return item;
      }
    }
    return null;
  }

  static String _normalize(String text) {
    return text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().trim();
  }
}
