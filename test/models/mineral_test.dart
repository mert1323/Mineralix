import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/models/mineral.dart';

void main() {
  group('Mineral model tests', () {
    test('JSON serialize and deserialize preserves all standard fields', () {
      final now = DateTime.utc(2026, 11, 1);
      final mineral = Mineral(
        id: 42,
        name: 'Quartz',
        nameTr: 'Kuvars',
        alternativeNames: const ['Kristal Kuvars', 'Silis'],
        materialType: MaterialType.mineral,
        category: 'Silikatlar',
        chemicalFormula: 'SiO2',
        chemicalComposition: 'Silisyum dioksit',
        hardnessMin: 7.0,
        hardnessMax: 7.0,
        luster: 'Vitreous',
        colors: const ['renksiz', 'beyaz', 'mor'],
        streak: 'beyaz',
        magneticBehavior: MagneticBehavior.nonMagnetic,
        cleavage: 'Yok',
        fracture: 'Konkoidal',
        specificGravityMin: 2.65,
        specificGravityMax: 2.66,
        crystalSystem: 'Trigonal',
        transparency: 'Saydam - Yarı saydam',
        tenacity: 'Kırılgan',
        description: 'Common silicate mineral.',
        descriptionTr: 'Yaygın silikat minerali.',
        formation: 'Magmatik, hidrotermal ve tortul ortamlarda oluşur.',
        commonUses: const ['Cam üretimi', 'Elektronik'],
        identificationNotes: 'Camı çizer, konkoidal kırılma gösterir.',
        imageUrl: 'https://example.org/quartz.jpg',
        additionalImages: const ['https://example.org/quartz2.jpg'],
        imageSource: 'Wikimedia Commons',
        imageLicense: 'CC BY-SA 4.0',
        sourceName: 'Mindat / Wikipedia',
        sourceUrl: 'https://en.wikipedia.org/wiki/Quartz',
        sourceReference: 'Klein & Dutrow',
        verificationStatus: VerificationStatus.verified,
        lastVerifiedAt: now,
        updatedAt: now,
      );

      final json = mineral.toJson();
      final decoded = Mineral.fromJson(json);

      expect(decoded.id, 42);
      expect(decoded.name, 'Quartz');
      expect(decoded.nameTr, 'Kuvars');
      expect(decoded.alternativeNames, ['Kristal Kuvars', 'Silis']);
      expect(decoded.materialType, MaterialType.mineral);
      expect(decoded.category, 'Silikatlar');
      expect(decoded.chemicalFormula, 'SiO2');
      expect(decoded.chemicalComposition, 'Silisyum dioksit');
      expect(decoded.hardnessMin, 7.0);
      expect(decoded.hardnessMax, 7.0);
      expect(decoded.hardnessLabel, '7');
      expect(decoded.luster, 'Vitreous');
      expect(decoded.colors, ['renksiz', 'beyaz', 'mor']);
      expect(decoded.streak, 'beyaz');
      expect(decoded.magneticBehavior, MagneticBehavior.nonMagnetic);
      expect(decoded.cleavage, 'Yok');
      expect(decoded.fracture, 'Konkoidal');
      expect(decoded.specificGravityMin, 2.65);
      expect(decoded.specificGravityMax, 2.66);
      expect(decoded.crystalSystem, 'Trigonal');
      expect(decoded.transparency, 'Saydam - Yarı saydam');
      expect(decoded.tenacity, 'Kırılgan');
      expect(decoded.descriptionTr, 'Yaygın silikat minerali.');
      expect(decoded.commonUses, ['Cam üretimi', 'Elektronik']);
      expect(decoded.hasVerifiedImage, isTrue);
      expect(decoded.verificationStatus, VerificationStatus.verified);
      expect(decoded.lastVerifiedAt, now);
    });

    test('Missing optional fields stay null instead of fabricated defaults',
        () {
      final decoded = Mineral.fromJson({
        'id': 1,
        'name': 'Calcite',
      });

      expect(decoded.id, 1);
      expect(decoded.name, 'Calcite');
      expect(decoded.nameTr, isNull);
      expect(decoded.hardnessMin, isNull);
      expect(decoded.hardnessMax, isNull);
      expect(decoded.hardnessLabel, isNull);
      expect(decoded.luster, isNull);
      expect(decoded.colors, isEmpty);
      expect(decoded.chemicalFormula, isNull);
      expect(decoded.magneticBehavior, MagneticBehavior.unknown);
      expect(decoded.verificationStatus, VerificationStatus.unverified);
      expect(decoded.materialType, MaterialType.mineral);
      expect(decoded.hasVerifiedImage, isFalse);
    });

    test('Explicit null values in JSON are handled safely', () {
      final decoded = Mineral.fromJson({
        'id': 2,
        'name': 'Pyrite',
        'name_tr': null,
        'formula': null,
        'description': null,
        'hardness': null,
        'hardness_max': null,
        'luster': null,
        'colors': null,
        'streak': null,
        'magnetic': null,
        'specific_gravity': null,
        'source_url': null,
        'verification_status': null,
      });

      expect(decoded.id, 2);
      expect(decoded.name, 'Pyrite');
      expect(decoded.description, isNull);
      expect(decoded.hardnessMin, isNull);
      expect(decoded.luster, isNull);
      expect(decoded.colors, isEmpty);
      expect(decoded.magneticBehavior, MagneticBehavior.unknown);
      expect(decoded.verificationStatus, VerificationStatus.unverified);
    });

    test(
        'Invalid data throws FormatException or sanitizes out-of-range numbers',
        () {
      expect(
        () => Mineral.fromJson({'name': 'NoId'}),
        throwsFormatException,
      );
      expect(
        () => Mineral.fromJson({'id': -3, 'name': 'BadId'}),
        throwsFormatException,
      );
      expect(
        () => Mineral.fromJson({'id': 5, 'name': '   '}),
        throwsFormatException,
      );
      expect(
        Mineral.tryFromJson({'id': 5, 'name': ''}),
        isNull,
      );

      final sanitized = Mineral.fromJson({
        'id': 10,
        'name': 'TestMineral',
        'hardnessMin': 15.0,
        'hardnessMax': -2.0,
        'specificGravityMin': -1.5,
      });
      expect(sanitized.hardnessMin, isNull);
      expect(sanitized.hardnessMax, isNull);
      expect(sanitized.specificGravityMin, isNull);

      final swapped = Mineral.fromJson({
        'id': 11,
        'name': 'SwappedRange',
        'hardnessMin': 7.5,
        'hardnessMax': 6.5,
      });
      expect(swapped.hardnessMin, 6.5);
      expect(swapped.hardnessMax, 7.5);
    });

    test('Mineral and rock distinction works explicitly and from category', () {
      final granite = Mineral.fromJson({
        'id': 100,
        'name': 'Granite',
        'nameTr': 'Granit',
        'materialType': 'rock',
        'category': 'Magmatik Kayaçlar',
      });
      final basaltFromCategory = Mineral.fromJson({
        'id': 101,
        'name': 'Basalt',
        'category': 'Magmatik Kayaçlar',
      });
      final quartz = Mineral.fromJson({
        'id': 102,
        'name': 'Quartz',
        'category': 'Silikatlar',
      });

      expect(granite.materialType, MaterialType.rock);
      expect(granite.isRock, isTrue);
      expect(granite.isMineral, isFalse);
      expect(basaltFromCategory.isRock, isTrue);
      expect(quartz.isMineral, isTrue);
      expect(quartz.isRock, isFalse);
    });
  });
}
