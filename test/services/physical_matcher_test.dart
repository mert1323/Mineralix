import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/models/mineral.dart';
import 'package:mineralix/models/physical_criteria.dart';
import 'package:mineralix/services/physical_matcher.dart';

void main() {
  const matcher = PhysicalMatcher();

  const catalog = [
    Mineral(
      id: 1,
      name: 'Quartz',
      nameTr: 'Kuvars',
      materialType: MaterialType.mineral,
      hardnessMin: 7.0,
      hardnessMax: 7.0,
      luster: 'Vitreous',
      colors: ['şeffaf', 'beyaz', 'mor'],
      streak: 'beyaz',
      magneticBehavior: MagneticBehavior.nonMagnetic,
      cleavage: 'Yok',
      fracture: 'Konkoidal',
      specificGravityMin: 2.65,
      specificGravityMax: 2.65,
      verificationStatus: VerificationStatus.verified,
    ),
    Mineral(
      id: 2,
      name: 'Magnetite',
      nameTr: 'Magnetit',
      materialType: MaterialType.mineral,
      hardnessMin: 5.5,
      hardnessMax: 6.5,
      luster: 'Metallic',
      colors: ['siyah', 'gri'],
      streak: 'siyah',
      magneticBehavior: MagneticBehavior.magnetic,
      cleavage: 'Yok',
      specificGravityMin: 5.17,
      specificGravityMax: 5.18,
      verificationStatus: VerificationStatus.verified,
    ),
    Mineral(
      id: 3,
      name: 'Hematite',
      nameTr: 'Hematit',
      materialType: MaterialType.mineral,
      hardnessMin: 5.5,
      hardnessMax: 6.5,
      luster: 'Metallic',
      colors: ['siyah', 'gri', 'kırmızı'],
      streak: 'kırmızı',
      magneticBehavior: MagneticBehavior.nonMagnetic,
      cleavage: 'Yok',
      specificGravityMin: 5.26,
      specificGravityMax: 5.26,
      verificationStatus: VerificationStatus.verified,
    ),
    Mineral(
      id: 4,
      name: 'Calcite',
      nameTr: 'Kalsit',
      materialType: MaterialType.mineral,
      hardnessMin: 3.0,
      hardnessMax: 3.0,
      luster: 'Vitreous',
      colors: ['beyaz', 'şeffaf', 'sarı'],
      streak: 'beyaz',
      magneticBehavior: MagneticBehavior.nonMagnetic,
      cleavage: 'Mükemmel rombohedral',
      specificGravityMin: 2.71,
      specificGravityMax: 2.71,
      verificationStatus: VerificationStatus.verified,
    ),
    Mineral(
      id: 5,
      name: 'Talc',
      nameTr: 'Talk',
      materialType: MaterialType.mineral,
      hardnessMin: 1.0,
      hardnessMax: 1.0,
      luster: 'Pearly',
      colors: ['beyaz', 'yeşil', 'gri'],
      streak: 'beyaz',
      magneticBehavior: MagneticBehavior.nonMagnetic,
      cleavage: 'Mükemmel bazal',
      specificGravityMin: 2.70,
      specificGravityMax: 2.80,
      verificationStatus: VerificationStatus.verified,
    ),
    Mineral(
      id: 6,
      name: 'Chromite',
      nameTr: 'Kromit',
      materialType: MaterialType.mineral,
      hardnessMin: 5.5,
      hardnessMax: 5.5,
      luster: 'Metallic',
      colors: ['siyah', 'kahverengi'],
      streak: 'kahverengi',
      magneticBehavior: MagneticBehavior.weaklyMagnetic,
      specificGravityMin: 4.50,
      specificGravityMax: 4.80,
      verificationStatus: VerificationStatus.verified,
    ),
  ];

  group('PhysicalMatcher tests', () {
    test('Matches hardness interval rather than single hardcoded value', () {
      const criteria = PhysicalCriteria(
        hardnessTest: HardnessTestResult.scratchesGlass,
        luster: 'Vitreous',
        colors: ['beyaz'],
      );

      final outcome = matcher.match(criteria, catalog);
      expect(outcome.candidates, isNotEmpty);
      expect(outcome.candidates.first.mineral.name, 'Quartz');
      expect(outcome.candidates.first.matchedFeatures,
          contains(contains('Sertlik uyumlu')));
      // Calcite (3.0) should have a hardness conflict if included
      final calcite =
          outcome.candidates.where((c) => c.mineral.name == 'Calcite').toList();
      if (calcite.isNotEmpty) {
        expect(calcite.first.conflictingFeatures, isNotEmpty);
      }
    });

    test('Distinguishes magnetic, weakly magnetic, and non-magnetic minerals',
        () {
      const magCriteria = PhysicalCriteria(
        hardnessTest: HardnessTestResult.scratchesGlass,
        luster: 'Metallic',
        magneticBehavior: MagneticBehavior.magnetic,
      );
      final magOutcome = matcher.match(magCriteria, catalog);
      expect(magOutcome.candidates.first.mineral.name, 'Magnetite');

      final hematite =
          magOutcome.candidates.firstWhere((c) => c.mineral.name == 'Hematite');
      expect(hematite.conflictingFeatures,
          contains(contains('Manyetik davranış çelişiyor')));

      const weakCriteria = PhysicalCriteria(
        luster: 'Metallic',
        magneticBehavior: MagneticBehavior.weaklyMagnetic,
        streak: 'kahverengi',
      );
      final weakOutcome = matcher.match(weakCriteria, catalog);
      expect(weakOutcome.candidates.first.mineral.name, 'Chromite');
    });

    test('Matches luster types including Pearly', () {
      const criteria = PhysicalCriteria(
        hardnessTest: HardnessTestResult.scratchedByFingernail,
        luster: 'Pearly',
      );
      final outcome = matcher.match(criteria, catalog);
      expect(outcome.candidates.first.mineral.name, 'Talc');
      expect(outcome.candidates.first.matchScore, 100);
    });

    test('Unknown user inputs are not penalized', () {
      const partialCriteria = PhysicalCriteria(
        hardnessTest: HardnessTestResult.scratchesGlass,
        luster: 'Vitreous',
      );
      final outcome = matcher.match(partialCriteria, catalog);
      final quartz =
          outcome.candidates.firstWhere((c) => c.mineral.name == 'Quartz');
      expect(quartz.matchScore, 100);
      expect(quartz.conflictingFeatures, isEmpty);
      expect(quartz.missingInformation, isNotEmpty);
    });

    test('Conflicting features reduce score and are listed explicitly', () {
      const conflicting = PhysicalCriteria(
        hardnessTest: HardnessTestResult.scratchedByCopperCoin,
        luster: 'Metallic',
        streak: 'kırmızı',
        magneticBehavior: MagneticBehavior.magnetic,
      );
      final outcome = matcher.match(conflicting, catalog);
      expect(outcome.candidates, isNotEmpty);
      for (final candidate in outcome.candidates) {
        expect(candidate.conflictingFeatures, isNotEmpty);
        expect(candidate.matchScore, lessThan(100));
      }
    });

    test('Ranks up to 5 candidates in descending order', () {
      const broadCriteria = PhysicalCriteria(
        luster: 'Metallic',
        colors: ['siyah'],
      );
      final outcome = matcher.match(broadCriteria, catalog);
      expect(outcome.candidates.length, lessThanOrEqualTo(5));
      for (int i = 0; i < outcome.candidates.length - 1; i++) {
        expect(
          outcome.candidates[i].matchScore,
          greaterThanOrEqualTo(outcome.candidates[i + 1].matchScore),
        );
      }
    });

    test('Insufficient input flags guidance and suggests additional test', () {
      const emptyCriteria = PhysicalCriteria();
      final emptyOutcome = matcher.match(emptyCriteria, catalog);
      expect(emptyOutcome.candidates, isEmpty);
      expect(emptyOutcome.isInsufficientInput, isTrue);
      expect(emptyOutcome.nextRecommendedTest, isNotNull);

      const singleFeature = PhysicalCriteria(colors: ['beyaz']);
      final singleOutcome = matcher.match(singleFeature, catalog);
      expect(singleOutcome.isInsufficientInput, isTrue);
      expect(
          singleOutcome.guidanceMessage, contains('Tek bir fiziksel özellik'));
      expect(singleOutcome.nextRecommendedTest, isNotNull);
    });
  });
}
