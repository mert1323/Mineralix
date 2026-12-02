import 'mineral.dart';

/// Qualitative Mohs hardness interval derived from safe field scratch tests.
enum HardnessTestResult {
  scratchedByFingernail,
  scratchedByCopperCoin,
  scratchedBySteelKnife,
  scratchesGlass,
  scratchesQuartz,
  unknown;

  /// Mohs interval [min, max] represented by this observation.
  (double, double)? get mohsRange => switch (this) {
        HardnessTestResult.scratchedByFingernail => (1.0, 2.5),
        HardnessTestResult.scratchedByCopperCoin => (2.5, 3.5),
        HardnessTestResult.scratchedBySteelKnife => (3.5, 5.5),
        HardnessTestResult.scratchesGlass => (5.5, 10.0),
        HardnessTestResult.scratchesQuartz => (7.0, 10.0),
        HardnessTestResult.unknown => null,
      };

  String get labelTr => switch (this) {
        HardnessTestResult.scratchedByFingernail =>
          'Tırnakla çiziliyor (yaklaşık 1.0 - 2.5)',
        HardnessTestResult.scratchedByCopperCoin =>
          'Tırnak çizmez, bakır parayla çizilir (yaklaşık 2.5 - 3.5)',
        HardnessTestResult.scratchedBySteelKnife =>
          'Bakır çizmez, çelik bıçakla çizilir / camı çizmez (yaklaşık 3.5 - 5.5)',
        HardnessTestResult.scratchesGlass =>
          'Camı çizer (yaklaşık 5.5 ve üzeri)',
        HardnessTestResult.scratchesQuartz =>
          'Kuvarsı bile çizer (yaklaşık 7.0 ve üzeri)',
        HardnessTestResult.unknown => 'Bilinmiyor / Test edilmedi',
      };
}

/// Qualitative or measured specific gravity input.
enum SpecificGravityLevel {
  light,
  medium,
  heavy,
  veryHeavy,
  unknown;

  (double, double)? get range => switch (this) {
        SpecificGravityLevel.light => (0.3, 2.5),
        SpecificGravityLevel.medium => (2.5, 3.3),
        SpecificGravityLevel.heavy => (3.3, 5.0),
        SpecificGravityLevel.veryHeavy => (5.0, 20.0),
        SpecificGravityLevel.unknown => null,
      };

  String get labelTr => switch (this) {
        SpecificGravityLevel.light => 'Hafif (< 2.5)',
        SpecificGravityLevel.medium => 'Orta (2.5 - 3.3)',
        SpecificGravityLevel.heavy => 'Ağır (3.3 - 5.0)',
        SpecificGravityLevel.veryHeavy => 'Çok ağır (> 5.0)',
        SpecificGravityLevel.unknown => 'Bilinmiyor',
      };
}

/// Cleavage observation categories.
enum CleavageObservation {
  distinct,
  weakOrNone,
  unknown;

  String get labelTr => switch (this) {
        CleavageObservation.distinct => 'Belirgin / Düz yüzeyli dilinim var',
        CleavageObservation.weakOrNone => 'Dilinim yok veya belirsiz',
        CleavageObservation.unknown => 'Bilinmiyor',
      };
}

/// Optional physical test inputs entered by the user.
class PhysicalCriteria {
  final HardnessTestResult hardnessTest;
  final double? customHardnessMin;
  final double? customHardnessMax;
  final String? luster;
  final List<String> colors;
  final String? streak;
  final MagneticBehavior magneticBehavior;
  final CleavageObservation cleavage;
  final String? fracture;
  final String? transparency;
  final SpecificGravityLevel specificGravityLevel;
  final double? exactSpecificGravity;
  final MaterialType? materialTypeFilter;

  const PhysicalCriteria({
    this.hardnessTest = HardnessTestResult.unknown,
    this.customHardnessMin,
    this.customHardnessMax,
    this.luster,
    this.colors = const [],
    this.streak,
    this.magneticBehavior = MagneticBehavior.unknown,
    this.cleavage = CleavageObservation.unknown,
    this.fracture,
    this.transparency,
    this.specificGravityLevel = SpecificGravityLevel.unknown,
    this.exactSpecificGravity,
    this.materialTypeFilter,
  });

  (double, double)? get effectiveHardnessRange {
    if (customHardnessMin != null || customHardnessMax != null) {
      final minVal = (customHardnessMin ?? customHardnessMax!).clamp(1.0, 10.0);
      final maxVal = (customHardnessMax ?? customHardnessMin!).clamp(1.0, 10.0);
      return minVal <= maxVal ? (minVal, maxVal) : (maxVal, minVal);
    }
    return hardnessTest.mohsRange;
  }

  (double, double)? get effectiveSpecificGravityRange {
    if (exactSpecificGravity != null && exactSpecificGravity! > 0) {
      final delta = exactSpecificGravity! * 0.1;
      return (exactSpecificGravity! - delta, exactSpecificGravity! + delta);
    }
    return specificGravityLevel.range;
  }

  bool get hasHardness => effectiveHardnessRange != null;
  bool get hasLuster => luster != null && luster!.trim().isNotEmpty;
  bool get hasColors => colors.isNotEmpty;
  bool get hasStreak => streak != null && streak!.trim().isNotEmpty;
  bool get hasMagnetic => magneticBehavior != MagneticBehavior.unknown;
  bool get hasCleavage => cleavage != CleavageObservation.unknown;
  bool get hasFracture => fracture != null && fracture!.trim().isNotEmpty;
  bool get hasTransparency =>
      transparency != null && transparency!.trim().isNotEmpty;
  bool get hasSpecificGravity => effectiveSpecificGravityRange != null;

  int get knownFeatureCount {
    int count = 0;
    if (hasHardness) count++;
    if (hasLuster) count++;
    if (hasColors) count++;
    if (hasStreak) count++;
    if (hasMagnetic) count++;
    if (hasCleavage) count++;
    if (hasFracture) count++;
    if (hasTransparency) count++;
    if (hasSpecificGravity) count++;
    return count;
  }
}
