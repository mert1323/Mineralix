import '../models/mineral.dart';
import '../models/physical_criteria.dart';

class PhysicalMatchOutcome {
  final List<IdentifyResult> candidates;
  final bool isInsufficientInput;
  final String? guidanceMessage;
  final String? nextRecommendedTest;

  const PhysicalMatchOutcome({
    required this.candidates,
    required this.isInsufficientInput,
    this.guidanceMessage,
    this.nextRecommendedTest,
  });
}

/// Independent explainable physical property matching service.
class PhysicalMatcher {
  static const int defaultMaxResults = 5;

  const PhysicalMatcher();

  PhysicalMatchOutcome match(
    PhysicalCriteria criteria,
    List<Mineral> catalog, {
    int maxResults = defaultMaxResults,
  }) {
    final filteredCatalog = criteria.materialTypeFilter == null
        ? catalog
        : catalog
            .where((m) => m.materialType == criteria.materialTypeFilter)
            .toList();

    if (criteria.knownFeatureCount == 0) {
      return PhysicalMatchOutcome(
        candidates: const [],
        isInsufficientInput: true,
        guidanceMessage:
            'Hiçbir fiziksel özellik girilmedi. Güvenilir adaylar listeleyebilmek için en az iki fiziksel test sonucu girin.',
        nextRecommendedTest: _suggestNextTest(criteria, const []),
      );
    }

    final scored = <IdentifyResult>[];
    for (final record in filteredCatalog) {
      final result = _scoreCandidate(criteria, record);
      if (result != null) {
        scored.add(result);
      }
    }

    scored.sort((a, b) {
      final scoreCmp = b.matchScore.compareTo(a.matchScore);
      if (scoreCmp != 0) return scoreCmp;
      final conflictCmp =
          a.conflictingFeatures.length.compareTo(b.conflictingFeatures.length);
      if (conflictCmp != 0) return conflictCmp;
      final verifiedCmp = a.mineral.verificationStatus.index
          .compareTo(b.mineral.verificationStatus.index);
      if (verifiedCmp != 0) return verifiedCmp;
      return a.mineral.displayName.compareTo(b.mineral.displayName);
    });

    final top = scored.take(maxResults).toList();
    final insufficient = criteria.knownFeatureCount < 2 ||
        top.isEmpty ||
        top.first.matchScore < 40;

    final nextTest = _suggestNextTest(criteria, top);
    String? guidance;
    if (top.isEmpty) {
      guidance =
          'Girilen özelliklerle uyumlu kayıt bulunamadı. Gözlemlerinizi gözden geçirin veya emin olmadığınız alanları "Bilinmiyor" olarak bırakın.';
    } else if (criteria.knownFeatureCount < 2) {
      guidance =
          'Tek bir fiziksel özellik kesin ayrım için yeterli değildir. Sonuçları daraltmak için en az bir ek test daha ekleyin.';
    } else if (top.first.matchScore < 40) {
      guidance =
          'Eşleşme puanları düşük ve çelişen özellikler mevcut. Ek doğrulama testleri yapılması önerilir.';
    }

    return PhysicalMatchOutcome(
      candidates: top,
      isInsufficientInput: insufficient,
      guidanceMessage: guidance,
      nextRecommendedTest: nextTest,
    );
  }

  IdentifyResult? _scoreCandidate(PhysicalCriteria criteria, Mineral mineral) {
    double earned = 0;
    double maxPossible = 0;
    final matched = <String>[];
    final conflicts = <String>[];
    final missing = <String>[];

    // 1. Sertlik aralığı (ağırlık: 25)
    final userHardness = criteria.effectiveHardnessRange;
    if (userHardness != null) {
      maxPossible += 25;
      final mMin = mineral.hardnessMin ?? mineral.hardnessMax;
      final mMax = mineral.hardnessMax ?? mineral.hardnessMin;
      if (mMin == null || mMax == null) {
        missing.add('Kayıtta sertlik verisi bulunmuyor');
      } else if (_rangesOverlap(userHardness.$1, userHardness.$2, mMin, mMax)) {
        earned += 25;
        matched.add('Sertlik uyumlu (Mohs ${mineral.hardnessLabel})');
      } else {
        final dist =
            _rangeDistance(userHardness.$1, userHardness.$2, mMin, mMax);
        if (dist <= 0.5) {
          earned += 12;
          matched.add(
            'Sertlik sınıra yakın (Mohs ${mineral.hardnessLabel})',
          );
        } else {
          earned -= 18;
          conflicts.add(
            'Sertlik çelişiyor (kayıt: Mohs ${mineral.hardnessLabel})',
          );
        }
      }
    } else {
      missing.add('Sertlik testi girilmedi');
    }

    // 2. Parlaklık (ağırlık: 20)
    if (criteria.hasLuster) {
      maxPossible += 20;
      final mLuster = mineral.luster;
      if (mLuster == null) {
        missing.add('Kayıtta parlaklık verisi bulunmuyor');
      } else {
        final uNorm = _normalizeLuster(criteria.luster!);
        final mNorm = _normalizeLuster(mLuster);
        if (uNorm == mNorm) {
          earned += 20;
          matched.add('Parlaklık uyumlu (${_lusterLabelTr(mNorm)})');
        } else if (_areRelatedLusters(uNorm, mNorm)) {
          earned += 9;
          matched.add(
            'Parlaklık kısmen yakın (${_lusterLabelTr(mNorm)})',
          );
        } else {
          earned -= 15;
          conflicts.add(
            'Parlaklık farklı (${_lusterLabelTr(mNorm)})',
          );
        }
      }
    } else {
      missing.add('Parlaklık bilgisi girilmedi');
    }

    // 3. Çizgi rengi (ağırlık: 18)
    if (criteria.hasStreak) {
      maxPossible += 18;
      final mStreak = mineral.streak;
      if (mStreak == null) {
        missing.add('Kayıtta çizgi rengi bulunmuyor');
      } else {
        final uS = _normalizeTr(criteria.streak!);
        final mS = _normalizeTr(mStreak);
        if (mS == uS || mS.contains(uS) || uS.contains(mS)) {
          earned += 18;
          matched.add('Çizgi rengi uyumlu ($mStreak)');
        } else {
          earned -= 14;
          conflicts.add('Çizgi rengi çelişiyor (kayıt: $mStreak)');
        }
      }
    } else {
      missing.add('Çizgi rengi testi girilmedi');
    }

    // 4. Manyetik özellik (ağırlık: 15)
    if (criteria.hasMagnetic) {
      maxPossible += 15;
      final mMag = mineral.magneticBehavior;
      final uMag = criteria.magneticBehavior;
      if (mMag == MagneticBehavior.unknown) {
        missing.add('Kayıtta manyetik veri bulunmuyor');
      } else if (mMag == uMag) {
        earned += 15;
        matched.add('Manyetik davranış uyumlu (${mMag.labelTr})');
      } else if ((mMag == MagneticBehavior.magnetic &&
              uMag == MagneticBehavior.weaklyMagnetic) ||
          (mMag == MagneticBehavior.weaklyMagnetic &&
              uMag == MagneticBehavior.magnetic)) {
        earned += 8;
        matched.add('Manyetik tepki kısmen uyumlu (${mMag.labelTr})');
      } else {
        earned -= 20;
        conflicts.add(
          'Manyetik davranış çelişiyor (kayıt: ${mMag.labelTr})',
        );
      }
    } else {
      missing.add('Manyetik özellik test edilmedi');
    }

    // 5. Renk (ağırlık: 12)
    if (criteria.hasColors) {
      maxPossible += 12;
      if (mineral.colors.isEmpty) {
        missing.add('Kayıtta renk bilgisi bulunmuyor');
      } else {
        final uColors = criteria.colors.map(_normalizeTr).toSet();
        final mColors = mineral.colors.map(_normalizeTr).toList();
        final common = mColors.where(
          (mc) => uColors.any((uc) => mc.contains(uc) || uc.contains(mc)),
        );
        if (common.isNotEmpty) {
          earned += 12;
          matched.add('Renk uyumlu (${common.join(', ')})');
        } else {
          earned -= 6;
          conflicts.add(
            'Renk tipik değil (bilinen renkler: ${mineral.colors.take(3).join(', ')})',
          );
        }
      }
    } else {
      missing.add('Renk seçilmedi');
    }

    // 6. Özgül ağırlık (ağırlık: 10)
    final userSg = criteria.effectiveSpecificGravityRange;
    if (userSg != null) {
      maxPossible += 10;
      final sgMin = mineral.specificGravityMin ?? mineral.specificGravityMax;
      final sgMax = mineral.specificGravityMax ?? mineral.specificGravityMin;
      if (sgMin == null || sgMax == null) {
        missing.add('Kayıtta özgül ağırlık verisi bulunmuyor');
      } else if (_rangesOverlap(userSg.$1, userSg.$2, sgMin, sgMax)) {
        earned += 10;
        matched.add('Özgül ağırlık uyumlu (${mineral.specificGravityLabel})');
      } else {
        final dist = _rangeDistance(userSg.$1, userSg.$2, sgMin, sgMax);
        if (dist <= 0.35) {
          earned += 4;
          matched.add(
            'Özgül ağırlık yakın (${mineral.specificGravityLabel})',
          );
        } else {
          earned -= 10;
          conflicts.add(
            'Özgül ağırlık farklı (kayıt: ${mineral.specificGravityLabel})',
          );
        }
      }
    }

    // 7. Dilinim (ağırlık: 8)
    if (criteria.hasCleavage) {
      maxPossible += 8;
      final mCleavage = mineral.cleavage;
      if (mCleavage == null) {
        missing.add('Kayıtta dilinim bilgisi bulunmuyor');
      } else {
        final cNorm = _normalizeTr(mCleavage);
        final isNone = cNorm.startsWith('yok') || cNorm.contains('belirsiz');
        final matches =
            (criteria.cleavage == CleavageObservation.weakOrNone && isNone) ||
                (criteria.cleavage == CleavageObservation.distinct && !isNone);
        if (matches) {
          earned += 8;
          matched.add('Dilinim uyumlu ($mCleavage)');
        } else {
          earned -= 7;
          conflicts.add('Dilinim farklı (kayıt: $mCleavage)');
        }
      }
    }

    // 8. Kırılma (ağırlık: 6)
    if (criteria.hasFracture) {
      maxPossible += 6;
      final mFrac = mineral.fracture;
      if (mFrac == null) {
        missing.add('Kayıtta kırılma verisi bulunmuyor');
      } else {
        final uF = _normalizeTr(criteria.fracture!);
        final mF = _normalizeTr(mFrac);
        if (mF.contains(uF) || uF.contains(mF)) {
          earned += 6;
          matched.add('Kırılma uyumlu ($mFrac)');
        } else {
          earned -= 5;
          conflicts.add('Kırılma farklı (kayıt: $mFrac)');
        }
      }
    }

    // 9. Saydamlık (ağırlık: 6)
    if (criteria.hasTransparency) {
      maxPossible += 6;
      final mTrans = mineral.transparency;
      if (mTrans == null) {
        missing.add('Kayıtta saydamlık verisi bulunmuyor');
      } else {
        final uT = _normalizeTr(criteria.transparency!);
        final mT = _normalizeTr(mTrans);
        if (_transparencyMatches(uT, mT)) {
          earned += 6;
          matched.add('Saydamlık uyumlu ($mTrans)');
        } else {
          earned -= 5;
          conflicts.add('Saydamlık farklı (kayıt: $mTrans)');
        }
      }
    }

    if (maxPossible <= 0 || matched.isEmpty) {
      return null;
    }

    final normalizedScore = ((earned / maxPossible) * 100).clamp(0.0, 100.0);
    if (normalizedScore <= 0 && conflicts.length >= matched.length) {
      return null;
    }

    final candidateNextTest = _suggestNextTestForCandidate(criteria, mineral);

    return IdentifyResult(
      mineral: mineral,
      matchScore: double.parse(normalizedScore.toStringAsFixed(1)),
      physicalScore: double.parse(normalizedScore.toStringAsFixed(1)),
      matchedFeatures: matched,
      conflictingFeatures: conflicts,
      missingInformation: missing,
      nextSuggestedTest: candidateNextTest,
    );
  }

  String _suggestNextTest(
    PhysicalCriteria criteria,
    List<IdentifyResult> top,
  ) {
    if (!criteria.hasHardness) {
      return 'Tırnak, bakır para ve cam ile güvenli sertlik aralığı testi yapın.';
    }
    if (!criteria.hasLuster) {
      return 'Işık altında parlaklık türünü (metalik, camsı, mat vb.) inceleyin.';
    }
    if (!criteria.hasStreak) {
      return 'Sırsız seramik plaka üzerinde çizgi rengi testi yapın.';
    }
    if (!criteria.hasMagnetic) {
      return 'Mıknatıs yaklaştırarak manyetik tepkiyi gözlemleyin.';
    }
    if (!criteria.hasSpecificGravity) {
      return 'Örneğin boyutuna göre elde ağırlık (özgül ağırlık) hissini değerlendirin.';
    }
    if (!criteria.hasCleavage) {
      return 'Düz yansıtıcı dilinim yüzeyleri veya kabuksu (konkoidal) kırılma olup olmadığına bakın.';
    }
    if (top.length > 1) {
      return 'İlk iki aday arasındaki ayrım için detay sayfalarındaki ayırt edici notları karşılaştırın.';
    }
    return 'Sonucu doğrulamak için kayıt sayfasındaki ayırt edici gözlem notlarını kontrol edin.';
  }

  String _suggestNextTestForCandidate(
    PhysicalCriteria criteria,
    Mineral candidate,
  ) {
    if (!criteria.hasStreak && candidate.streak != null) {
      return 'Çizgi rengi testi yapın (beklenen: ${candidate.streak}).';
    }
    if (!criteria.hasHardness && candidate.hardnessLabel != null) {
      return 'Referans malzemelerle sertlik testi yapın (kayıt: Mohs ${candidate.hardnessLabel}).';
    }
    if (!criteria.hasMagnetic &&
        candidate.magneticBehavior != MagneticBehavior.unknown) {
      return 'Mıknatıs testi yapın (beklenen: ${candidate.magneticBehavior.labelTr}).';
    }
    if (!criteria.hasLuster && candidate.luster != null) {
      return 'Yüzey parlaklığını kontrol edin (beklenen: ${_lusterLabelTr(_normalizeLuster(candidate.luster!))}).';
    }
    if (!criteria.hasCleavage && candidate.cleavage != null) {
      return 'Dilinim yüzeylerini inceleyin (kayıt: ${candidate.cleavage}).';
    }
    if (candidate.identificationNotes != null) {
      return candidate.identificationNotes!;
    }
    return _suggestNextTest(criteria, const []);
  }

  static bool _rangesOverlap(
      double aMin, double aMax, double bMin, double bMax) {
    return aMin <= bMax && bMin <= aMax;
  }

  static double _rangeDistance(
      double aMin, double aMax, double bMin, double bMax) {
    if (aMax < bMin) return bMin - aMax;
    if (bMax < aMin) return aMin - bMax;
    return 0;
  }

  static String _normalizeTr(String input) {
    return input.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().trim();
  }

  static String _normalizeLuster(String raw) {
    final lower = _normalizeTr(raw);
    if (lower.contains('metal')) return 'metallic';
    if (lower.contains('vitreous') || lower.contains('cams')) return 'vitreous';
    if (lower.contains('pearly') || lower.contains('inci')) return 'pearly';
    if (lower.contains('silky') || lower.contains('ipek')) return 'silky';
    if (lower.contains('resinous') || lower.contains('reçine')) {
      return 'resinous';
    }
    if (lower.contains('greasy') ||
        lower.contains('yağ') ||
        lower.contains('mumsu')) {
      return 'greasy';
    }
    if (lower.contains('dull') ||
        lower.contains('earthy') ||
        lower.contains('mat') ||
        lower.contains('toprak')) {
      return 'dull';
    }
    if (lower.contains('adamantine') || lower.contains('elmas')) {
      return 'adamantine';
    }
    return lower;
  }

  static bool _areRelatedLusters(String a, String b) {
    const groups = [
      {'vitreous', 'adamantine', 'resinous'},
      {'pearly', 'silky', 'greasy'},
      {'greasy', 'resinous', 'dull'},
    ];
    return groups.any((g) => g.contains(a) && g.contains(b));
  }

  static String _lusterLabelTr(String normalized) => switch (normalized) {
        'metallic' => 'Metalik',
        'vitreous' => 'Camsı',
        'pearly' => 'İnci',
        'silky' => 'İpeksi',
        'resinous' => 'Reçinemsi',
        'greasy' => 'Yağlı/Mumsu',
        'dull' => 'Mat/Topraksı',
        'adamantine' => 'Elmas',
        _ => normalized,
      };

  static bool _transparencyMatches(String user, String mineral) {
    if (user == 'saydam') {
      return mineral.contains('saydam') && !mineral.startsWith('yarı saydam');
    }
    if (user == 'yarı saydam') {
      return mineral.contains('yarı saydam');
    }
    if (user == 'opak') {
      return mineral.contains('opak');
    }
    return mineral.contains(user) || user.contains(mineral);
  }
}
