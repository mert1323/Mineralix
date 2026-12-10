import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/catalog_material.dart';
import '../models/mineral.dart';
import '../utils/catalog_text_normalizer.dart';

/// Safe, non-destructive migration of legacy `minerals` rows into the v2
/// `geological_materials`, details, names, classifications, and source tables.
class CatalogMigration {
  const CatalogMigration._();

  static const Set<String> _knownGroupNames = {
    'feldspar',
    'mica',
    'garnet',
    'olivine',
    'tourmaline',
    'serpentine',
  };

  static const Set<String> _knownMineraloidNames = {
    'limonite',
    'obsidian',
    'opal',
  };

  static const Set<String> _knownQuartzVarieties = {
    'ametist',
    'amethyst',
    'dumanlı kuvars',
    'smoky quartz',
    'pembe kuvars',
    'rose quartz',
    'sitrin',
    'citrine',
  };

  static Future<MigrationReport> migrateV1MineralsToV2(
    DatabaseExecutor db,
  ) async {
    final rows = await db.query('minerals', orderBy: 'id ASC');
    int migrated = 0;
    int skipped = 0;
    final ambiguous = <String>[];
    final relationshipNotes = <String>[];
    final pendingVarieties = <_PendingVariety>[];

    // Pass 1: Migrate all legacy minerals preserving exact IDs first.
    for (final row in rows) {
      final result = await _syncLegacyRowToCatalog(
        db,
        row,
        deferVarietiesTo: pendingVarieties,
      );
      if (result.migrated) {
        migrated++;
      } else {
        skipped++;
      }
      ambiguous.addAll(result.ambiguousNotes);
      relationshipNotes.addAll(result.relationshipNotes);
    }

    // Pass 2: Create/link derived varieties after legacy IDs are reserved.
    for (final pv in pendingVarieties) {
      await _ensureVarietyLinked(
        db,
        varietyName: pv.varietyName,
        parentMaterialId: pv.parentMaterialId,
        parentMineralClassId: pv.parentMineralClassId,
        verificationStatus: pv.verificationStatus,
        now: pv.now,
      );
    }

    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert(
      'catalog_versions',
      {
        'version_code': '2.0.0-v1-migrated',
        'schema_version': 2,
        'source_summary': 'Legacy minerals table migrated to v2 catalog',
        'record_count': migrated,
        'applied_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await db.insert(
      'sync_history',
      {
        'sync_type': 'migration_v1_to_v2',
        'status': 'completed',
        'added_count': migrated,
        'updated_count': 0,
        'error_summary': ambiguous.isEmpty
            ? null
            : 'Belirsiz tür eşleşmeleri raporlandı: ${ambiguous.length}',
        'started_at': now,
        'finished_at': now,
      },
    );

    final report = MigrationReport(
      migratedCount: migrated,
      skippedCount: skipped,
      ambiguousMappings: ambiguous,
      relationshipNotes: relationshipNotes,
    );

    await db.insert(
      'db_metadata',
      {
        'key': 'last_migration_report',
        'value': jsonEncode({
          'migratedCount': report.migratedCount,
          'skippedCount': report.skippedCount,
          'ambiguousMappings': report.ambiguousMappings,
          'relationshipNotes': report.relationshipNotes,
        }),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return report;
  }

  static Future<MigrationReport> syncMineralModelToCatalog(
    DatabaseExecutor db,
    Mineral mineral,
  ) async {
    final row = <String, Object?>{
      'id': mineral.id,
      'name': mineral.name,
      'name_tr': mineral.nameTr,
      'alternative_names': jsonEncode(mineral.alternativeNames),
      'material_type': mineral.materialType.jsonValue,
      'category': mineral.category,
      'chemical_formula': mineral.chemicalFormula,
      'chemical_composition': mineral.chemicalComposition,
      'crystal_system': mineral.crystalSystem,
      'source_name': mineral.sourceName,
      'verification_status': mineral.verificationStatus.jsonValue,
      'last_verified_at': mineral.lastVerifiedAt?.toIso8601String(),
      'updated_at': mineral.updatedAt?.toIso8601String(),
      'description_tr': mineral.descriptionTr,
      'description': mineral.description,
    };
    final res = await _syncLegacyRowToCatalog(db, row);
    return MigrationReport(
      migratedCount: res.migrated ? 1 : 0,
      skippedCount: res.migrated ? 0 : 1,
      ambiguousMappings: res.ambiguousNotes,
      relationshipNotes: res.relationshipNotes,
    );
  }

  static Future<_RowSyncOutcome> _syncLegacyRowToCatalog(
    DatabaseExecutor db,
    Map<String, Object?> row, {
    List<_PendingVariety>? deferVarietiesTo,
  }) async {
    final id = row['id'] as int?;
    final rawName = row['name'] as String?;
    if (id == null || rawName == null || rawName.trim().isEmpty) {
      return const _RowSyncOutcome(migrated: false);
    }

    final name = rawName.trim();
    final nameTr = (row['name_tr'] as String?)?.trim();
    final rawType =
        (row['material_type'] as String? ?? 'mineral').toLowerCase();
    final category = (row['category'] as String?)?.trim();
    final now = DateTime.now().toUtc().toIso8601String();
    final updatedAt = (row['updated_at'] as String?) ?? now;
    final normName = CatalogTextNormalizer.normalizeForSearch(name);
    final normNameTr = nameTr != null && nameTr.isNotEmpty
        ? CatalogTextNormalizer.normalizeForSearch(nameTr)
        : null;

    final ambiguous = <String>[];
    final relationshipNotes = <String>[];

    // Map legacy material type safely without silent overwriting
    late final GeologicalMaterialType mappedType;
    if (rawType == 'rock') {
      mappedType = GeologicalMaterialType.rock;
    } else if (_knownMineraloidNames.contains(normName)) {
      mappedType = GeologicalMaterialType.mineraloid;
      ambiguous.add(
        '$name (#$id): eski şemada mineral olarak kayıtlıydı, mineraloid olarak eşlendi.',
      );
    } else if (_knownGroupNames.contains(normName)) {
      mappedType = GeologicalMaterialType.mineralSpecies;
      ambiguous.add(
        '$name (#$id): mineral grubu/türü ayrımı belirsiz; otomatik grup birleştirmesi yapılmadan korundu.',
      );
    } else {
      mappedType = GeologicalMaterialType.mineralSpecies;
    }

    final mappedVerification = _mapVerificationStatus(
      row['verification_status'] as String?,
    );

    final int? mineralClassId =
        mappedType.isRock ? null : _resolveMineralClassificationId(category);
    final int? rockClassId =
        mappedType.isRock ? _resolveRockClassificationId(category) : null;

    final baseSlug = CatalogTextNormalizer.toSlug(name);
    final slug = await _resolveUniqueSlug(
      db,
      baseSlug.isEmpty ? 'material-$id' : baseSlug,
      id,
    );

    final existing = await db.query(
      'geological_materials',
      columns: ['id', 'created_at'],
      where: 'legacy_mineral_id = ?',
      whereArgs: [id],
      limit: 1,
    );

    final int materialId;
    if (existing.isEmpty) {
      final idTaken = (await db.query(
        'geological_materials',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      ))
          .isNotEmpty;

      materialId = await db.insert(
        'geological_materials',
        {
          if (!idTaken) 'id': id,
          'slug': slug,
          'name': name,
          'name_tr': nameTr,
          'normalized_name': normName,
          'normalized_name_tr': normNameTr,
          'material_type': mappedType.dbValue,
          'status': 'active',
          'verification_status': mappedVerification.dbValue,
          'mineral_classification_id': mineralClassId,
          'rock_classification_id': rockClassId,
          'legacy_mineral_id': id,
          'is_example':
              mappedVerification == CatalogVerificationStatus.unverified
                  ? 1
                  : 0,
          'created_at': updatedAt,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      materialId = existing.first['id'] as int;
      await db.update(
        'geological_materials',
        {
          'slug': slug,
          'name': name,
          'name_tr': nameTr,
          'normalized_name': normName,
          'normalized_name_tr': normNameTr,
          'material_type': mappedType.dbValue,
          'verification_status': mappedVerification.dbValue,
          'mineral_classification_id': mineralClassId,
          'rock_classification_id': rockClassId,
          'updated_at': updatedAt,
        },
        where: 'id = ?',
        whereArgs: [materialId],
      );
    }

    if (mappedType.isRock) {
      await db.insert(
        'rock_details',
        {
          'material_id': materialId,
          'rock_origin_type': _inferRockOrigin(category),
          'texture': null,
          'mineral_composition_summary': row['chemical_composition'] as String?,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.insert(
        'mineral_details',
        {
          'material_id': materialId,
          'formula': row['chemical_formula'] as String?,
          'crystal_system': row['crystal_system'] as String?,
          'ima_status': null,
          'ima_reference': null,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    // Names table: English preferred, Turkish preferred, and alternative names
    await _insertName(
      db,
      materialId: materialId,
      languageCode: 'en',
      name: name,
      nameType: NameType.preferred,
      verificationStatus: mappedVerification,
      createdAt: updatedAt,
    );

    if (nameTr != null && nameTr.isNotEmpty) {
      await _insertName(
        db,
        materialId: materialId,
        languageCode: 'tr',
        name: nameTr,
        nameType: NameType.preferred,
        verificationStatus: mappedVerification,
        createdAt: updatedAt,
      );
    }

    final altRaw = row['alternative_names'];
    final altList = _decodeList(altRaw);
    for (final alt in altList) {
      final altNorm = CatalogTextNormalizer.normalizeForSearch(alt);
      if (normName == 'quartz' && _knownQuartzVarieties.contains(altNorm)) {
        // Variety must NOT be saved as synonym_of; register/report as variety_of
        relationshipNotes.add(
          '$alt, Quartz kaydının eş anlamlısı değil çeşididir (variety_of olarak değerlendirilmelidir).',
        );
        if (deferVarietiesTo != null) {
          deferVarietiesTo.add(
            _PendingVariety(
              varietyName: alt,
              parentMaterialId: materialId,
              parentMineralClassId: mineralClassId,
              verificationStatus: mappedVerification,
              now: updatedAt,
            ),
          );
        } else {
          await _ensureVarietyLinked(
            db,
            varietyName: alt,
            parentMaterialId: materialId,
            parentMineralClassId: mineralClassId,
            verificationStatus: mappedVerification,
            now: updatedAt,
          );
        }
        continue;
      }

      await _insertName(
        db,
        materialId: materialId,
        languageCode: 'tr',
        name: alt,
        nameType: NameType.alternative,
        verificationStatus: mappedVerification,
        createdAt: updatedAt,
      );
    }

    final sourceId = _resolveSourceId(row['source_name'] as String?);
    await db.insert(
      'material_source_records',
      {
        'material_id': materialId,
        'source_id': sourceId,
        'source_record_identifier': 'legacy:$id',
        'source_name_value': name,
        'verification_status': mappedVerification.dbValue,
        'verified_at': row['last_verified_at'] as String?,
        'notes': 'Legacy minerals kaydı ile ilişkilendirildi.',
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    return _RowSyncOutcome(
      migrated: true,
      ambiguousNotes: ambiguous,
      relationshipNotes: relationshipNotes,
    );
  }

  static Future<void> _ensureVarietyLinked(
    DatabaseExecutor db, {
    required String varietyName,
    required int parentMaterialId,
    required int? parentMineralClassId,
    required CatalogVerificationStatus verificationStatus,
    required String now,
  }) async {
    final norm = CatalogTextNormalizer.normalizeForSearch(varietyName);
    final slug = CatalogTextNormalizer.toSlug(varietyName);

    final existing = await db.query(
      'geological_materials',
      columns: ['id'],
      where: 'slug = ? OR normalized_name = ? OR normalized_name_tr = ?',
      whereArgs: [slug, norm, norm],
      limit: 1,
    );

    final int varietyId;
    if (existing.isNotEmpty) {
      varietyId = existing.first['id'] as int;
    } else {
      varietyId = await db.insert('geological_materials', {
        'slug': slug,
        'name': varietyName,
        'name_tr': varietyName,
        'normalized_name': norm,
        'normalized_name_tr': norm,
        'material_type': GeologicalMaterialType.mineralVariety.dbValue,
        'status': 'active',
        'verification_status': verificationStatus.dbValue,
        'mineral_classification_id': parentMineralClassId,
        'rock_classification_id': null,
        'legacy_mineral_id': null,
        'is_example': 0,
        'created_at': now,
        'updated_at': now,
      });

      await _insertName(
        db,
        materialId: varietyId,
        languageCode: 'tr',
        name: varietyName,
        nameType: NameType.preferred,
        verificationStatus: verificationStatus,
        createdAt: now,
      );
    }

    if (varietyId != parentMaterialId) {
      await db.insert(
        'material_relationships',
        {
          'source_material_id': varietyId,
          'target_material_id': parentMaterialId,
          'relationship_type': RelationshipType.varietyOf.dbValue,
          'source_id': 3,
          'verification_status': verificationStatus.dbValue,
          'notes': 'Migration sırasında çeşit (variety_of) ilişkisine taşındı.',
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  static Future<void> _insertName(
    DatabaseExecutor db, {
    required int materialId,
    required String languageCode,
    required String name,
    required NameType nameType,
    required CatalogVerificationStatus verificationStatus,
    required String createdAt,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await db.insert(
      'material_names',
      {
        'material_id': materialId,
        'language_code': languageCode,
        'name': trimmed,
        'normalized_name': CatalogTextNormalizer.normalizeForSearch(trimmed),
        'name_type': nameType.dbValue,
        'source_id': null,
        'verification_status': verificationStatus.dbValue,
        'created_at': createdAt,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  static Future<String> _resolveUniqueSlug(
    DatabaseExecutor db,
    String baseSlug,
    int materialId,
  ) async {
    final rows = await db.query(
      'geological_materials',
      columns: ['id'],
      where:
          'slug = ? AND (legacy_mineral_id IS NULL OR legacy_mineral_id != ?)',
      whereArgs: [baseSlug, materialId],
      limit: 1,
    );
    if (rows.isEmpty) return baseSlug;
    return '$baseSlug-$materialId';
  }

  static CatalogVerificationStatus _mapVerificationStatus(String? raw) {
    return CatalogVerificationStatus.tryParse(raw) ??
        CatalogVerificationStatus.unverified;
  }

  static int? _resolveMineralClassificationId(String? category) {
    if (category == null || category.isEmpty) return null;
    final norm = CatalogTextNormalizer.normalizeForSearch(category);
    if (norm.contains('dogal element') || norm.contains('native')) return 1;
    if (norm.contains('sulfur') || norm.contains('sulfid')) return 2;
    if (norm.contains('oksit') || norm.contains('oxide')) return 3;
    if (norm.contains('halojen') || norm.contains('halide')) return 4;
    if (norm.contains('karbonat') || norm.contains('carbonate')) return 5;
    if (norm.contains('borat') || norm.contains('borate')) return 6;
    if (norm.contains('sulfat') || norm.contains('sulfate')) return 7;
    if (norm.contains('fosfat') || norm.contains('phosphate')) return 8;
    if (norm.contains('silikat') || norm.contains('silicate')) return 9;
    if (norm.contains('organik') || norm.contains('organic')) return 10;
    return null;
  }

  static int? _resolveRockClassificationId(String? category) {
    if (category == null || category.isEmpty) return null;
    final norm = CatalogTextNormalizer.normalizeForSearch(category);
    if (norm.contains('plutonik')) return 4;
    if (norm.contains('volkanik')) return 5;
    if (norm.contains('magmatik') || norm.contains('igneous')) return 1;
    if (norm.contains('kirintili') || norm.contains('clastic')) return 6;
    if (norm.contains('kimyasal') || norm.contains('chemical')) return 7;
    if (norm.contains('organik')) return 8;
    if (norm.contains('tortul') || norm.contains('sedimentary')) return 2;
    if (norm.contains('bolgesel') || norm.contains('regional')) return 9;
    if (norm.contains('kontakt') || norm.contains('contact')) return 10;
    if (norm.contains('metamorfik') || norm.contains('metamorphic')) return 3;
    return null;
  }

  static String? _inferRockOrigin(String? category) {
    if (category == null) return null;
    final norm = CatalogTextNormalizer.normalizeForSearch(category);
    if (norm.contains('magmatik')) return 'magmatik';
    if (norm.contains('tortul')) return 'tortul';
    if (norm.contains('metamorfik')) return 'metamorfik';
    return null;
  }

  static int _resolveSourceId(String? sourceName) {
    if (sourceName == null || sourceName.trim().isEmpty) return 4;
    final lower = sourceName.toLowerCase();
    if (lower.contains('ima')) return 1;
    if (lower.contains('mta')) return 2;
    if (lower.contains('usgs') || lower.contains('wikipedia')) return 3;
    return 4;
  }

  static List<String> _decodeList(Object? raw) {
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.map((e) => e.toString()).toList();
    } catch (_) {}
    return const [];
  }
}

class _PendingVariety {
  final String varietyName;
  final int parentMaterialId;
  final int? parentMineralClassId;
  final CatalogVerificationStatus verificationStatus;
  final String now;

  const _PendingVariety({
    required this.varietyName,
    required this.parentMaterialId,
    required this.parentMineralClassId,
    required this.verificationStatus,
    required this.now,
  });
}

class _RowSyncOutcome {
  final bool migrated;
  final List<String> ambiguousNotes;
  final List<String> relationshipNotes;

  const _RowSyncOutcome({
    required this.migrated,
    this.ambiguousNotes = const [],
    this.relationshipNotes = const [],
  });
}
