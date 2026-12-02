import 'dart:convert';

/// Distinguishes individual minerals from multi-mineral rocks.
enum MaterialType {
  mineral,
  rock;

  String get jsonValue => name;

  String get labelTr => switch (this) {
        MaterialType.mineral => 'Mineral',
        MaterialType.rock => 'Kayaç',
      };

  static MaterialType fromJson(Object? value) {
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'rock' ||
          normalized == 'kayac' ||
          normalized == 'kayaç') {
        return MaterialType.rock;
      }
      if (normalized == 'mineral') {
        return MaterialType.mineral;
      }
    }
    return MaterialType.mineral;
  }
}

/// Magnetic response observed during testing or documented in sources.
enum MagneticBehavior {
  magnetic,
  weaklyMagnetic,
  nonMagnetic,
  unknown;

  String get jsonValue => switch (this) {
        MagneticBehavior.magnetic => 'magnetic',
        MagneticBehavior.weaklyMagnetic => 'weaklyMagnetic',
        MagneticBehavior.nonMagnetic => 'nonMagnetic',
        MagneticBehavior.unknown => 'unknown',
      };

  String get labelTr => switch (this) {
        MagneticBehavior.magnetic => 'Manyetik',
        MagneticBehavior.weaklyMagnetic => 'Zayıf manyetik',
        MagneticBehavior.nonMagnetic => 'Manyetik değil',
        MagneticBehavior.unknown => 'Bilinmiyor',
      };

  static MagneticBehavior fromJson(Object? value) {
    if (value is bool) {
      return value ? MagneticBehavior.magnetic : MagneticBehavior.nonMagnetic;
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase().replaceAll('_', '');
      switch (normalized) {
        case 'magnetic':
        case 'manyetik':
        case 'true':
          return MagneticBehavior.magnetic;
        case 'weaklymagnetic':
        case 'weakly magnetic':
        case 'zayıf manyetik':
        case 'zayif manyetik':
          return MagneticBehavior.weaklyMagnetic;
        case 'nonmagnetic':
        case 'non-magnetic':
        case 'non magnetic':
        case 'manyetik değil':
        case 'manyetik degil':
        case 'false':
          return MagneticBehavior.nonMagnetic;
        case 'unknown':
        case 'bilinmiyor':
          return MagneticBehavior.unknown;
      }
    }
    return MagneticBehavior.unknown;
  }
}

/// Scientific verification level of a record.
enum VerificationStatus {
  verified,
  partiallyVerified,
  unverified;

  String get jsonValue => name;

  String get labelTr => switch (this) {
        VerificationStatus.verified => 'Doğrulanmış',
        VerificationStatus.partiallyVerified => 'Kısmen Doğrulanmış',
        VerificationStatus.unverified => 'Doğrulanmamış',
      };

  static VerificationStatus fromJson(Object? value) {
    if (value is String) {
      final normalized = value.trim().toLowerCase().replaceAll('_', '');
      switch (normalized) {
        case 'verified':
        case 'dogrulanmis':
        case 'doğrulanmış':
          return VerificationStatus.verified;
        case 'partiallyverified':
        case 'partially verified':
        case 'kismendogrulanmis':
        case 'kısmen doğrulanmış':
          return VerificationStatus.partiallyVerified;
        case 'unverified':
        case 'dogrulanmamis':
        case 'doğrulanmamış':
          return VerificationStatus.unverified;
      }
    }
    return VerificationStatus.unverified;
  }
}

/// Standard unified model for both minerals and rocks.
class Mineral {
  // Kimlik ve isimlendirme
  final int id;
  final String name;
  final String? nameTr;
  final List<String> alternativeNames;
  final MaterialType materialType;
  final String? category;

  // Kimyasal bilgiler
  final String? chemicalFormula;
  final String? chemicalComposition;

  // Fiziksel özellikler (bilinmeyenler null kalır)
  final double? hardnessMin;
  final double? hardnessMax;
  final String? luster;
  final List<String> colors;
  final String? streak;
  final MagneticBehavior magneticBehavior;
  final String? cleavage;
  final String? fracture;
  final double? specificGravityMin;
  final double? specificGravityMax;
  final String? crystalSystem;
  final String? transparency;
  final String? tenacity;

  // Açıklamalar
  final String? description;
  final String? descriptionTr;
  final String? formation;
  final List<String> commonUses;
  final String? identificationNotes;

  // Görseller
  final String? imageUrl;
  final List<String> additionalImages;
  final String? imageSource;
  final String? imageLicense;

  // Kaynak ve doğrulama
  final String? sourceName;
  final String? sourceUrl;
  final String? sourceReference;
  final VerificationStatus verificationStatus;
  final DateTime? lastVerifiedAt;
  final DateTime? updatedAt;

  // Eski kaynak uyumluluk alanları
  final String? mtaSlug;
  final int? mindatId;

  const Mineral({
    required this.id,
    required this.name,
    this.nameTr,
    this.alternativeNames = const [],
    this.materialType = MaterialType.mineral,
    this.category,
    this.chemicalFormula,
    this.chemicalComposition,
    this.hardnessMin,
    this.hardnessMax,
    this.luster,
    this.colors = const [],
    this.streak,
    this.magneticBehavior = MagneticBehavior.unknown,
    this.cleavage,
    this.fracture,
    this.specificGravityMin,
    this.specificGravityMax,
    this.crystalSystem,
    this.transparency,
    this.tenacity,
    this.description,
    this.descriptionTr,
    this.formation,
    this.commonUses = const [],
    this.identificationNotes,
    this.imageUrl,
    this.additionalImages = const [],
    this.imageSource,
    this.imageLicense,
    this.sourceName,
    this.sourceUrl,
    this.sourceReference,
    this.verificationStatus = VerificationStatus.unverified,
    this.lastVerifiedAt,
    this.updatedAt,
    this.mtaSlug,
    this.mindatId,
  });

  // Eski kod uyumluluğu için yardımcı getter'lar
  String? get formula => chemicalFormula;
  double? get hardness => hardnessMin;
  double? get specificGravity => specificGravityMin;
  bool get magnetic =>
      magneticBehavior == MagneticBehavior.magnetic ||
      magneticBehavior == MagneticBehavior.weaklyMagnetic;

  bool get isMineral => materialType == MaterialType.mineral;
  bool get isRock => materialType == MaterialType.rock;

  /// Kullanıcıya gösterilecek birincil Türkçe/uluslararası ad.
  String get displayName {
    final tr = nameTr?.trim();
    if (tr != null && tr.isNotEmpty) return tr;
    return name;
  }

  /// Tercih edilen Türkçe açıklama, yoksa genel açıklama.
  String? get preferredDescription {
    final tr = descriptionTr?.trim();
    if (tr != null && tr.isNotEmpty) return tr;
    final en = description?.trim();
    if (en != null && en.isNotEmpty) return en;
    return null;
  }

  /// Sertlik aralığı metni; bilinmiyorsa null.
  String? get hardnessLabel {
    if (hardnessMin == null && hardnessMax == null) return null;
    final minVal = hardnessMin ?? hardnessMax!;
    final maxVal = hardnessMax ?? hardnessMin!;
    if ((maxVal - minVal).abs() < 0.001) {
      return _formatNum(minVal);
    }
    return '${_formatNum(minVal)} - ${_formatNum(maxVal)}';
  }

  /// Özgül ağırlık aralığı metni; bilinmiyorsa null.
  String? get specificGravityLabel {
    if (specificGravityMin == null && specificGravityMax == null) return null;
    final minVal = specificGravityMin ?? specificGravityMax!;
    final maxVal = specificGravityMax ?? specificGravityMin!;
    if ((maxVal - minVal).abs() < 0.001) {
      return _formatNum(minVal);
    }
    return '${_formatNum(minVal)} - ${_formatNum(maxVal)}';
  }

  /// Görselin hem URL hem kaynak/lisans bilgisi varsa doğrulanmış kabul edilir.
  bool get hasVerifiedImage =>
      imageUrl != null &&
      imageUrl!.trim().isNotEmpty &&
      imageSource != null &&
      imageSource!.trim().isNotEmpty &&
      imageLicense != null &&
      imageLicense!.trim().isNotEmpty;

  factory Mineral.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final int? parsedId = rawId is int
        ? rawId
        : (rawId is num
            ? rawId.toInt()
            : (rawId is String ? int.tryParse(rawId.trim()) : null));
    if (parsedId == null || parsedId <= 0) {
      throw FormatException('Geçersiz mineral/kayaç id değeri: $rawId');
    }

    final rawName = json['name'];
    if (rawName is! String || rawName.trim().isEmpty) {
      throw const FormatException('Mineral/kayaç name alanı zorunludur');
    }

    double? hMin = _parseHardness(
      json['hardnessMin'] ?? json['hardness_min'] ?? json['hardness'],
    );
    double? hMax = _parseHardness(
      json['hardnessMax'] ?? json['hardness_max'],
    );
    if (hMin != null && hMax != null && hMin > hMax) {
      final tmp = hMin;
      hMin = hMax;
      hMax = tmp;
    }

    double? sgMin = _parsePositiveDouble(
      json['specificGravityMin'] ??
          json['specific_gravity_min'] ??
          json['specificGravity'] ??
          json['specific_gravity'],
    );
    double? sgMax = _parsePositiveDouble(
      json['specificGravityMax'] ?? json['specific_gravity_max'],
    );
    if (sgMin != null && sgMax != null && sgMin > sgMax) {
      final tmp = sgMin;
      sgMin = sgMax;
      sgMax = tmp;
    }

    final magSource = json.containsKey('magneticBehavior')
        ? json['magneticBehavior']
        : (json.containsKey('magnetic_behavior')
            ? json['magnetic_behavior']
            : json['magnetic']);

    final rawType = json['materialType'] ?? json['material_type'];
    final categoryStr = _cleanString(json['category']);
    final inferredType = rawType != null
        ? MaterialType.fromJson(rawType)
        : _inferMaterialType(categoryStr);

    return Mineral(
      id: parsedId,
      name: rawName.trim(),
      nameTr: _cleanString(json['nameTr'] ?? json['name_tr']),
      alternativeNames: _parseStringList(
        json['alternativeNames'] ?? json['alternative_names'],
      ),
      materialType: inferredType,
      category: categoryStr,
      chemicalFormula: _cleanString(
        json['chemicalFormula'] ?? json['chemical_formula'] ?? json['formula'],
      ),
      chemicalComposition: _cleanString(
        json['chemicalComposition'] ?? json['chemical_composition'],
      ),
      hardnessMin: hMin,
      hardnessMax: hMax,
      luster: _cleanString(json['luster']),
      colors: _parseStringList(json['colors']),
      streak: _cleanString(json['streak']),
      magneticBehavior: MagneticBehavior.fromJson(magSource),
      cleavage: _cleanString(json['cleavage']),
      fracture: _cleanString(json['fracture']),
      specificGravityMin: sgMin,
      specificGravityMax: sgMax,
      crystalSystem: _cleanString(
        json['crystalSystem'] ?? json['crystal_system'],
      ),
      transparency: _cleanString(json['transparency']),
      tenacity: _cleanString(json['tenacity']),
      description: _cleanString(json['description']),
      descriptionTr: _cleanString(
        json['descriptionTr'] ?? json['description_tr'],
      ),
      formation: _cleanString(json['formation']),
      commonUses: _parseStringList(json['commonUses'] ?? json['common_uses']),
      identificationNotes: _cleanString(
        json['identificationNotes'] ?? json['identification_notes'],
      ),
      imageUrl: _cleanString(
        json['imageUrl'] ?? json['image_url'] ?? json['photo_url'],
      ),
      additionalImages: _parseStringList(
        json['additionalImages'] ?? json['additional_images'],
      ),
      imageSource: _cleanString(json['imageSource'] ?? json['image_source']),
      imageLicense: _cleanString(
        json['imageLicense'] ?? json['image_license'],
      ),
      sourceName: _cleanString(json['sourceName'] ?? json['source_name']),
      sourceUrl: _cleanString(json['sourceUrl'] ?? json['source_url']),
      sourceReference: _cleanString(
        json['sourceReference'] ?? json['source_reference'],
      ),
      verificationStatus: VerificationStatus.fromJson(
        json['verificationStatus'] ?? json['verification_status'],
      ),
      lastVerifiedAt: _parseDateTime(
        json['lastVerifiedAt'] ?? json['last_verified_at'],
      ),
      updatedAt: _parseDateTime(json['updatedAt'] ?? json['updated_at']),
      mtaSlug: _cleanString(json['mtaSlug'] ?? json['mta_slug']),
      mindatId: _parseInt(json['mindatId'] ?? json['mindat_id']),
    );
  }

  /// Hatalı kayıtları düşürmeden güvenli ayrıştırma yapar.
  static Mineral? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return Mineral.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'nameTr': nameTr,
        'alternativeNames': alternativeNames,
        'materialType': materialType.jsonValue,
        'category': category,
        'chemicalFormula': chemicalFormula,
        'chemicalComposition': chemicalComposition,
        'hardnessMin': hardnessMin,
        'hardnessMax': hardnessMax,
        'luster': luster,
        'colors': colors,
        'streak': streak,
        'magneticBehavior': magneticBehavior.jsonValue,
        'cleavage': cleavage,
        'fracture': fracture,
        'specificGravityMin': specificGravityMin,
        'specificGravityMax': specificGravityMax,
        'crystalSystem': crystalSystem,
        'transparency': transparency,
        'tenacity': tenacity,
        'description': description,
        'descriptionTr': descriptionTr,
        'formation': formation,
        'commonUses': commonUses,
        'identificationNotes': identificationNotes,
        'imageUrl': imageUrl,
        'additionalImages': additionalImages,
        'imageSource': imageSource,
        'imageLicense': imageLicense,
        'sourceName': sourceName,
        'sourceUrl': sourceUrl,
        'sourceReference': sourceReference,
        'verificationStatus': verificationStatus.jsonValue,
        'lastVerifiedAt': lastVerifiedAt?.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'mtaSlug': mtaSlug,
        'mindatId': mindatId,
      };

  Mineral copyWith({
    int? id,
    String? name,
    String? nameTr,
    List<String>? alternativeNames,
    MaterialType? materialType,
    String? category,
    String? chemicalFormula,
    String? chemicalComposition,
    double? hardnessMin,
    double? hardnessMax,
    String? luster,
    List<String>? colors,
    String? streak,
    MagneticBehavior? magneticBehavior,
    String? cleavage,
    String? fracture,
    double? specificGravityMin,
    double? specificGravityMax,
    String? crystalSystem,
    String? transparency,
    String? tenacity,
    String? description,
    String? descriptionTr,
    String? formation,
    List<String>? commonUses,
    String? identificationNotes,
    String? imageUrl,
    List<String>? additionalImages,
    String? imageSource,
    String? imageLicense,
    String? sourceName,
    String? sourceUrl,
    String? sourceReference,
    VerificationStatus? verificationStatus,
    DateTime? lastVerifiedAt,
    DateTime? updatedAt,
    String? mtaSlug,
    int? mindatId,
  }) {
    return Mineral(
      id: id ?? this.id,
      name: name ?? this.name,
      nameTr: nameTr ?? this.nameTr,
      alternativeNames: alternativeNames ?? this.alternativeNames,
      materialType: materialType ?? this.materialType,
      category: category ?? this.category,
      chemicalFormula: chemicalFormula ?? this.chemicalFormula,
      chemicalComposition: chemicalComposition ?? this.chemicalComposition,
      hardnessMin: hardnessMin ?? this.hardnessMin,
      hardnessMax: hardnessMax ?? this.hardnessMax,
      luster: luster ?? this.luster,
      colors: colors ?? this.colors,
      streak: streak ?? this.streak,
      magneticBehavior: magneticBehavior ?? this.magneticBehavior,
      cleavage: cleavage ?? this.cleavage,
      fracture: fracture ?? this.fracture,
      specificGravityMin: specificGravityMin ?? this.specificGravityMin,
      specificGravityMax: specificGravityMax ?? this.specificGravityMax,
      crystalSystem: crystalSystem ?? this.crystalSystem,
      transparency: transparency ?? this.transparency,
      tenacity: tenacity ?? this.tenacity,
      description: description ?? this.description,
      descriptionTr: descriptionTr ?? this.descriptionTr,
      formation: formation ?? this.formation,
      commonUses: commonUses ?? this.commonUses,
      identificationNotes: identificationNotes ?? this.identificationNotes,
      imageUrl: imageUrl ?? this.imageUrl,
      additionalImages: additionalImages ?? this.additionalImages,
      imageSource: imageSource ?? this.imageSource,
      imageLicense: imageLicense ?? this.imageLicense,
      sourceName: sourceName ?? this.sourceName,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceReference: sourceReference ?? this.sourceReference,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      lastVerifiedAt: lastVerifiedAt ?? this.lastVerifiedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      mtaSlug: mtaSlug ?? this.mtaSlug,
      mindatId: mindatId ?? this.mindatId,
    );
  }

  static MaterialType _inferMaterialType(String? category) {
    if (category == null) return MaterialType.mineral;
    final lower = category.toLowerCase();
    if (lower.contains('kayaç') ||
        lower.contains('kayac') ||
        lower.contains('rock') ||
        lower.contains('magmatik') ||
        lower.contains('tortul') ||
        lower.contains('metamorfik')) {
      return MaterialType.rock;
    }
    return MaterialType.mineral;
  }

  static String? _cleanString(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static List<String> _parseStringList(Object? value) {
    if (value is List) {
      return value
          .where((e) => e != null)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      final trimmed = value.trim();
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            return _parseStringList(decoded);
          }
        } catch (_) {
          // Virgülle ayrılmış düz metin olarak devam et.
        }
      }
      return trimmed
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  static double? _parseHardness(Object? value) {
    final parsed = _parseDouble(value);
    if (parsed == null) return null;
    if (parsed < 0 || parsed > 10) return null;
    return parsed;
  }

  static double? _parsePositiveDouble(Object? value) {
    final parsed = _parseDouble(value);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  static double? _parseDouble(Object? value) {
    if (value is num) {
      final d = value.toDouble();
      return d.isFinite ? d : null;
    }
    if (value is String) {
      return double.tryParse(value.trim().replaceAll(',', '.'));
    }
    return null;
  }

  static int? _parseInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value is DateTime) return value;
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim());
    }
    return null;
  }

  static String _formatNum(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }
}

/// Explanation-rich result returned by the identification engine.
class IdentifyResult {
  final Mineral mineral;

  /// Normalized 0-100 match score (NOT a calibrated statistical probability).
  final double matchScore;
  final List<String> matchedFeatures;
  final List<String> conflictingFeatures;
  final List<String> missingInformation;
  final String? nextSuggestedTest;
  final double? visualScore;
  final double? physicalScore;

  const IdentifyResult({
    required this.mineral,
    required this.matchScore,
    this.matchedFeatures = const [],
    this.conflictingFeatures = const [],
    this.missingInformation = const [],
    this.nextSuggestedTest,
    this.visualScore,
    this.physicalScore,
  });

  /// Backward compatibility for legacy callers reading matchPercentage.
  double get matchPercentage => matchScore;

  factory IdentifyResult.fromJson(Map<String, dynamic> json) {
    return IdentifyResult(
      mineral: Mineral.fromJson(json['mineral'] as Map<String, dynamic>),
      matchScore: (json['matchScore'] as num?)?.toDouble() ??
          (json['match_score'] as num?)?.toDouble() ??
          (json['match_percentage'] as num?)?.toDouble() ??
          (json['matchPercentage'] as num?)?.toDouble() ??
          0,
      matchedFeatures: (json['matchedFeatures'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      conflictingFeatures: (json['conflictingFeatures'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      missingInformation: (json['missingInformation'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      nextSuggestedTest: json['nextSuggestedTest'] as String?,
      visualScore: (json['visualScore'] as num?)?.toDouble(),
      physicalScore: (json['physicalScore'] as num?)?.toDouble(),
    );
  }
}
