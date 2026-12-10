/// Distinct geological material categories separated at the database level.
enum GeologicalMaterialType {
  mineralSpecies('mineral_species', 'Mineral Türü'),
  mineralGroup('mineral_group', 'Mineral Grubu'),
  mineralVariety('mineral_variety', 'Mineral Çeşidi'),
  mineralSeries('mineral_series', 'Mineral Serisi'),
  rock('rock', 'Kayaç'),
  mineraloid('mineraloid', 'Mineraloid'),
  meteorite('meteorite', 'Meteorit');

  final String dbValue;
  final String labelTr;

  const GeologicalMaterialType(this.dbValue, this.labelTr);

  bool get isRock => this == GeologicalMaterialType.rock;
  bool get isMineralFamily =>
      this == GeologicalMaterialType.mineralSpecies ||
      this == GeologicalMaterialType.mineralGroup ||
      this == GeologicalMaterialType.mineralVariety ||
      this == GeologicalMaterialType.mineralSeries;

  static GeologicalMaterialType? tryParse(Object? value) {
    if (value is! String) return null;
    final normalized = value.trim().toLowerCase().replaceAll('-', '_');
    for (final t in GeologicalMaterialType.values) {
      if (t.dbValue == normalized || t.name.toLowerCase() == normalized) {
        return t;
      }
    }
    if (normalized == 'mineral') return GeologicalMaterialType.mineralSpecies;
    return null;
  }
}

/// Lifecycle state of a catalog entry (prefer deactivation/deprecation over deletion).
enum MaterialStatus {
  active('active', 'Aktif'),
  inactive('inactive', 'Pasif'),
  deprecated('deprecated', 'Kullanımdan Kaldırılmış'),
  discredited('discredited', 'Geçersiz Sayılmış');

  final String dbValue;
  final String labelTr;

  const MaterialStatus(this.dbValue, this.labelTr);

  static MaterialStatus? tryParse(Object? value) {
    if (value is! String) return null;
    final norm = value.trim().toLowerCase();
    for (final s in MaterialStatus.values) {
      if (s.dbValue == norm) return s;
    }
    return null;
  }
}

/// Verification status for catalog records, names, and source links.
enum CatalogVerificationStatus {
  verified('verified', 'Doğrulanmış'),
  partiallyVerified('partially_verified', 'Kısmen Doğrulanmış'),
  unverified('unverified', 'Doğrulanmamış'),
  deprecated('deprecated', 'Kullanımdan Kaldırılmış'),
  discredited('discredited', 'Geçersiz Sayılmış');

  final String dbValue;
  final String labelTr;

  const CatalogVerificationStatus(this.dbValue, this.labelTr);

  static CatalogVerificationStatus? tryParse(Object? value) {
    if (value is! String) return null;
    final norm = value.trim().toLowerCase().replaceAll(' ', '_');
    switch (norm) {
      case 'verified':
        return CatalogVerificationStatus.verified;
      case 'partially_verified':
      case 'partiallyverified':
        return CatalogVerificationStatus.partiallyVerified;
      case 'unverified':
        return CatalogVerificationStatus.unverified;
      case 'deprecated':
        return CatalogVerificationStatus.deprecated;
      case 'discredited':
        return CatalogVerificationStatus.discredited;
      default:
        return null;
    }
  }
}

/// Typed relationships between geological materials.
enum RelationshipType {
  varietyOf('variety_of', 'Çeşididir', isHierarchical: true),
  memberOfGroup('member_of_group', 'Grubunun üyesidir', isHierarchical: true),
  memberOfSeries('member_of_series', 'Serisinin üyesidir',
      isHierarchical: true),
  polymorphOf('polymorph_of', 'Polimorfudur', isHierarchical: false),
  synonymOf('synonym_of', 'Eş anlamlısıdır', isHierarchical: true),
  subtypeOf('subtype_of', 'Alt türüdür', isHierarchical: true),
  composedOf('composed_of', 'Bileşenlerinden oluşur', isHierarchical: true),
  relatedTo('related_to', 'İlişkili materyaldir', isHierarchical: false);

  final String dbValue;
  final String labelTr;
  final bool isHierarchical;

  const RelationshipType(
    this.dbValue,
    this.labelTr, {
    required this.isHierarchical,
  });

  static RelationshipType? tryParse(Object? value) {
    if (value is! String) return null;
    final norm = value.trim().toLowerCase().replaceAll('-', '_');
    for (final r in RelationshipType.values) {
      if (r.dbValue == norm || r.name.toLowerCase() == norm) {
        return r;
      }
    }
    return null;
  }
}

enum NameType {
  preferred('preferred'),
  synonym('synonym'),
  historical('historical'),
  tradeName('trade_name'),
  alternative('alternative');

  final String dbValue;
  const NameType(this.dbValue);

  static NameType? tryParse(Object? value) {
    if (value is! String) return null;
    final norm = value.trim().toLowerCase().replaceAll('-', '_');
    for (final n in NameType.values) {
      if (n.dbValue == norm || n.name.toLowerCase() == norm) {
        return n;
      }
    }
    return null;
  }
}

enum UsagePermissionStatus {
  openLicensed('open_licensed'),
  permissionGranted('permission_granted'),
  referenceOnly('reference_only'),
  restrictedNoBulkCopy('restricted_no_bulk_copy');

  final String dbValue;
  const UsagePermissionStatus(this.dbValue);

  static UsagePermissionStatus tryParse(Object? value) {
    if (value is! String) return UsagePermissionStatus.referenceOnly;
    final norm = value.trim().toLowerCase();
    for (final u in UsagePermissionStatus.values) {
      if (u.dbValue == norm) return u;
    }
    return UsagePermissionStatus.referenceOnly;
  }
}

class GeologicalMaterial {
  final int? id;
  final String slug;
  final String name;
  final String? nameTr;
  final String normalizedName;
  final String? normalizedNameTr;
  final GeologicalMaterialType materialType;
  final MaterialStatus status;
  final CatalogVerificationStatus verificationStatus;
  final int? mineralClassificationId;
  final int? rockClassificationId;
  final int? legacyMineralId;
  final bool isExample;
  final DateTime createdAt;
  final DateTime updatedAt;

  const GeologicalMaterial({
    this.id,
    required this.slug,
    required this.name,
    this.nameTr,
    required this.normalizedName,
    this.normalizedNameTr,
    required this.materialType,
    this.status = MaterialStatus.active,
    this.verificationStatus = CatalogVerificationStatus.unverified,
    this.mineralClassificationId,
    this.rockClassificationId,
    this.legacyMineralId,
    this.isExample = false,
    required this.createdAt,
    required this.updatedAt,
  });

  String get displayName {
    final tr = nameTr?.trim();
    if (tr != null && tr.isNotEmpty) return tr;
    return name;
  }

  factory GeologicalMaterial.fromMap(Map<String, Object?> map) {
    return GeologicalMaterial(
      id: map['id'] as int?,
      slug: map['slug'] as String,
      name: map['name'] as String,
      nameTr: map['name_tr'] as String?,
      normalizedName: map['normalized_name'] as String,
      normalizedNameTr: map['normalized_name_tr'] as String?,
      materialType: GeologicalMaterialType.tryParse(map['material_type']) ??
          GeologicalMaterialType.mineralSpecies,
      status: MaterialStatus.tryParse(map['status']) ?? MaterialStatus.active,
      verificationStatus:
          CatalogVerificationStatus.tryParse(map['verification_status']) ??
              CatalogVerificationStatus.unverified,
      mineralClassificationId: map['mineral_classification_id'] as int?,
      rockClassificationId: map['rock_classification_id'] as int?,
      legacyMineralId: map['legacy_mineral_id'] as int?,
      isExample: (map['is_example'] as int? ?? 0) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

class MineralDetail {
  final int materialId;
  final String? formula;
  final String? crystalSystem;
  final String? imaStatus;
  final String? imaReference;
  final DateTime updatedAt;

  const MineralDetail({
    required this.materialId,
    this.formula,
    this.crystalSystem,
    this.imaStatus,
    this.imaReference,
    required this.updatedAt,
  });

  factory MineralDetail.fromMap(Map<String, Object?> map) {
    return MineralDetail(
      materialId: map['material_id'] as int,
      formula: map['formula'] as String?,
      crystalSystem: map['crystal_system'] as String?,
      imaStatus: map['ima_status'] as String?,
      imaReference: map['ima_reference'] as String?,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

class RockDetail {
  final int materialId;
  final String? rockOriginType;
  final String? texture;
  final String? mineralCompositionSummary;
  final DateTime updatedAt;

  const RockDetail({
    required this.materialId,
    this.rockOriginType,
    this.texture,
    this.mineralCompositionSummary,
    required this.updatedAt,
  });

  factory RockDetail.fromMap(Map<String, Object?> map) {
    return RockDetail(
      materialId: map['material_id'] as int,
      rockOriginType: map['rock_origin_type'] as String?,
      texture: map['texture'] as String?,
      mineralCompositionSummary: map['mineral_composition_summary'] as String?,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

class MaterialNameEntry {
  final int? id;
  final int materialId;
  final String languageCode;
  final String name;
  final String normalizedName;
  final NameType nameType;
  final int? sourceId;
  final CatalogVerificationStatus verificationStatus;
  final DateTime createdAt;

  const MaterialNameEntry({
    this.id,
    required this.materialId,
    required this.languageCode,
    required this.name,
    required this.normalizedName,
    required this.nameType,
    this.sourceId,
    this.verificationStatus = CatalogVerificationStatus.unverified,
    required this.createdAt,
  });

  factory MaterialNameEntry.fromMap(Map<String, Object?> map) {
    return MaterialNameEntry(
      id: map['id'] as int?,
      materialId: map['material_id'] as int,
      languageCode: map['language_code'] as String,
      name: map['name'] as String,
      normalizedName: map['normalized_name'] as String,
      nameType: NameType.tryParse(map['name_type']) ?? NameType.alternative,
      sourceId: map['source_id'] as int?,
      verificationStatus:
          CatalogVerificationStatus.tryParse(map['verification_status']) ??
              CatalogVerificationStatus.unverified,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class MaterialRelationship {
  final int? id;
  final int sourceMaterialId;
  final int targetMaterialId;
  final RelationshipType relationshipType;
  final int? sourceId;
  final CatalogVerificationStatus verificationStatus;
  final String? notes;
  final DateTime createdAt;

  const MaterialRelationship({
    this.id,
    required this.sourceMaterialId,
    required this.targetMaterialId,
    required this.relationshipType,
    this.sourceId,
    this.verificationStatus = CatalogVerificationStatus.unverified,
    this.notes,
    required this.createdAt,
  });

  factory MaterialRelationship.fromMap(Map<String, Object?> map) {
    return MaterialRelationship(
      id: map['id'] as int?,
      sourceMaterialId: map['source_material_id'] as int,
      targetMaterialId: map['target_material_id'] as int,
      relationshipType: RelationshipType.tryParse(map['relationship_type']) ??
          RelationshipType.relatedTo,
      sourceId: map['source_id'] as int?,
      verificationStatus:
          CatalogVerificationStatus.tryParse(map['verification_status']) ??
              CatalogVerificationStatus.unverified,
      notes: map['notes'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class CatalogSource {
  final int? id;
  final String sourceName;
  final String? sourceUrl;
  final String? publisher;
  final String? publicationDate;
  final DateTime accessedAt;
  final String? licenseName;
  final String? licenseUrl;
  final UsagePermissionStatus usagePermissionStatus;
  final String? notes;

  const CatalogSource({
    this.id,
    required this.sourceName,
    this.sourceUrl,
    this.publisher,
    this.publicationDate,
    required this.accessedAt,
    this.licenseName,
    this.licenseUrl,
    this.usagePermissionStatus = UsagePermissionStatus.referenceOnly,
    this.notes,
  });

  factory CatalogSource.fromMap(Map<String, Object?> map) {
    return CatalogSource(
      id: map['id'] as int?,
      sourceName: map['source_name'] as String,
      sourceUrl: map['source_url'] as String?,
      publisher: map['publisher'] as String?,
      publicationDate: map['publication_date'] as String?,
      accessedAt: DateTime.parse(map['accessed_at'] as String),
      licenseName: map['license_name'] as String?,
      licenseUrl: map['license_url'] as String?,
      usagePermissionStatus:
          UsagePermissionStatus.tryParse(map['usage_permission_status']),
      notes: map['notes'] as String?,
    );
  }
}

class MaterialSourceRecord {
  final int? id;
  final int materialId;
  final int sourceId;
  final String? sourceRecordIdentifier;
  final String? sourceNameValue;
  final CatalogVerificationStatus verificationStatus;
  final DateTime? verifiedAt;
  final String? notes;

  const MaterialSourceRecord({
    this.id,
    required this.materialId,
    required this.sourceId,
    this.sourceRecordIdentifier,
    this.sourceNameValue,
    this.verificationStatus = CatalogVerificationStatus.unverified,
    this.verifiedAt,
    this.notes,
  });

  factory MaterialSourceRecord.fromMap(Map<String, Object?> map) {
    return MaterialSourceRecord(
      id: map['id'] as int?,
      materialId: map['material_id'] as int,
      sourceId: map['source_id'] as int,
      sourceRecordIdentifier: map['source_record_identifier'] as String?,
      sourceNameValue: map['source_name_value'] as String?,
      verificationStatus:
          CatalogVerificationStatus.tryParse(map['verification_status']) ??
              CatalogVerificationStatus.unverified,
      verifiedAt: map['verified_at'] != null
          ? DateTime.tryParse(map['verified_at'] as String)
          : null,
      notes: map['notes'] as String?,
    );
  }
}

class CatalogPageResult<T> {
  final List<T> items;
  final int totalCount;
  final int limit;
  final int offset;

  const CatalogPageResult({
    required this.items,
    required this.totalCount,
    required this.limit,
    required this.offset,
  });

  bool get hasMore => offset + items.length < totalCount;
}

class MigrationReport {
  final int migratedCount;
  final int skippedCount;
  final List<String> ambiguousMappings;
  final List<String> relationshipNotes;

  const MigrationReport({
    required this.migratedCount,
    required this.skippedCount,
    this.ambiguousMappings = const [],
    this.relationshipNotes = const [],
  });
}
