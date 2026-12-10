import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../database/mineral_database.dart';
import '../../models/catalog_material.dart';
import '../../utils/catalog_text_normalizer.dart';
import '../../utils/csv_table_parser.dart';
import 'catalog_data_validator.dart';
import 'classification_importer.dart';
import 'duplicate_detector.dart';

/// Shared transactional upsert engine for MineralCatalogImporter & RockCatalogImporter.
class MaterialCatalogImportSupport {
  const MaterialCatalogImportSupport._();

  static Future<CatalogImportSummary> importMaps({
    required MineralDatabase database,
    required CatalogDataValidator validator,
    required DuplicateDetector duplicateDetector,
    required List<Map<String, dynamic>> rawRows,
    required bool expectRock,
  }) async {
    if (rawRows.isEmpty) {
      return const CatalogImportSummary(inserted: 0, updated: 0);
    }

    final validated = <CatalogImportRecord>[];
    for (final raw in rawRows) {
      final outcome = validator.validateMaterialMap(
        raw,
        expectRock: expectRock,
      );
      if (!outcome.isValid) {
        throw CatalogImportException(outcome.errors.join(' '));
      }
      validated.add(outcome.value!);
    }

    final db = await database.database;
    int inserted = 0;
    int updated = 0;

    await db.transaction((txn) async {
      for (final record in validated) {
        final int? sourceId = await _resolveOrCreateSource(
          txn,
          record.sourceName,
        );

        final int? existingId = await duplicateDetector.findExistingMaterialId(
          txn,
          slug: record.slug,
          name: record.name,
          materialType: record.materialType,
          sourceId: sourceId,
          sourceRecordIdentifier: record.sourceRecordIdentifier,
        );

        int? mineralClassId;
        int? rockClassId;
        if (record.classificationSlug != null) {
          final classTable =
              expectRock ? 'rock_classifications' : 'mineral_classifications';
          final classRows = await txn.query(
            classTable,
            columns: ['id'],
            where: 'slug = ?',
            whereArgs: [
              CatalogTextNormalizer.toSlug(record.classificationSlug!)
            ],
            limit: 1,
          );
          if (classRows.isEmpty) {
            throw CatalogImportException(
              'Sınıflandırma bulunamadı (${record.classificationSlug}) - kayıt: ${record.name}',
            );
          }
          final cid = classRows.first['id'] as int;
          if (expectRock) {
            rockClassId = cid;
          } else {
            mineralClassId = cid;
          }
        }

        final now = DateTime.now().toUtc().toIso8601String();
        final normName = CatalogTextNormalizer.normalizeForSearch(record.name);
        final normNameTr = record.nameTr != null
            ? CatalogTextNormalizer.normalizeForSearch(record.nameTr!)
            : null;

        final int materialId;
        if (existingId == null) {
          materialId = await txn.insert('geological_materials', {
            'slug': record.slug,
            'name': record.name,
            'name_tr': record.nameTr,
            'normalized_name': normName,
            'normalized_name_tr': normNameTr,
            'material_type': record.materialType.dbValue,
            'status': record.status.dbValue,
            'verification_status': record.verificationStatus.dbValue,
            'mineral_classification_id': mineralClassId,
            'rock_classification_id': rockClassId,
            'is_example': record.isExample ? 1 : 0,
            'created_at': now,
            'updated_at': now,
          });
          inserted++;
        } else {
          materialId = existingId;
          await txn.update(
            'geological_materials',
            {
              'name': record.name,
              if (record.nameTr != null) 'name_tr': record.nameTr,
              'normalized_name': normName,
              if (normNameTr != null) 'normalized_name_tr': normNameTr,
              'material_type': record.materialType.dbValue,
              'status': record.status.dbValue,
              'verification_status': record.verificationStatus.dbValue,
              if (mineralClassId != null)
                'mineral_classification_id': mineralClassId,
              if (rockClassId != null) 'rock_classification_id': rockClassId,
              'updated_at': now,
            },
            where: 'id = ?',
            whereArgs: [materialId],
          );
          updated++;
        }

        if (expectRock) {
          await txn.insert(
            'rock_details',
            {
              'material_id': materialId,
              'rock_origin_type': record.rockOriginType,
              'texture': record.texture,
              'mineral_composition_summary': record.mineralCompositionSummary,
              'updated_at': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        } else {
          await txn.insert(
            'mineral_details',
            {
              'material_id': materialId,
              'formula': record.formula,
              'crystal_system': record.crystalSystem,
              'ima_status': record.imaStatus,
              'ima_reference': record.imaReference,
              'updated_at': now,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        await _upsertName(
          txn,
          materialId: materialId,
          languageCode: 'en',
          name: record.name,
          nameType: NameType.preferred,
          sourceId: sourceId,
          verificationStatus: record.verificationStatus,
          now: now,
        );
        if (record.nameTr != null) {
          await _upsertName(
            txn,
            materialId: materialId,
            languageCode: 'tr',
            name: record.nameTr!,
            nameType: NameType.preferred,
            sourceId: sourceId,
            verificationStatus: record.verificationStatus,
            now: now,
          );
        }
        for (final alt in record.alternativeNames) {
          await _upsertName(
            txn,
            materialId: materialId,
            languageCode: 'tr',
            name: alt,
            nameType: NameType.alternative,
            sourceId: sourceId,
            verificationStatus: record.verificationStatus,
            now: now,
          );
        }

        if (sourceId != null) {
          await txn.insert(
            'material_source_records',
            {
              'material_id': materialId,
              'source_id': sourceId,
              'source_record_identifier': record.sourceRecordIdentifier,
              'source_name_value': record.name,
              'verification_status': record.verificationStatus.dbValue,
              'verified_at': record.verificationStatus ==
                      CatalogVerificationStatus.verified
                  ? now
                  : null,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
    });

    return CatalogImportSummary(inserted: inserted, updated: updated);
  }

  static Future<int?> _resolveOrCreateSource(
    DatabaseExecutor txn,
    String? sourceName,
  ) async {
    if (sourceName == null || sourceName.trim().isEmpty) return null;
    final trimmed = sourceName.trim();
    final rows = await txn.query(
      'catalog_sources',
      columns: ['id'],
      where: 'LOWER(source_name) = ?',
      whereArgs: [trimmed.toLowerCase()],
      limit: 1,
    );
    if (rows.isNotEmpty) return rows.first['id'] as int;

    return await txn.insert('catalog_sources', {
      'source_name': trimmed,
      'accessed_at': DateTime.now().toUtc().toIso8601String(),
      'usage_permission_status': UsagePermissionStatus.referenceOnly.dbValue,
    });
  }

  static Future<void> _upsertName(
    DatabaseExecutor txn, {
    required int materialId,
    required String languageCode,
    required String name,
    required NameType nameType,
    required int? sourceId,
    required CatalogVerificationStatus verificationStatus,
    required String now,
  }) async {
    await txn.insert(
      'material_names',
      {
        'material_id': materialId,
        'language_code': languageCode,
        'name': name,
        'normalized_name': CatalogTextNormalizer.normalizeForSearch(name),
        'name_type': nameType.dbValue,
        'source_id': sourceId,
        'verification_status': verificationStatus.dbValue,
        'created_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}

/// Idempotent, transactional importer for mineral species, groups, varieties,
/// series, mineraloids, and meteorites.
class MineralCatalogImporter {
  final MineralDatabase _database;
  final CatalogDataValidator _validator;
  final DuplicateDetector _duplicateDetector;

  MineralCatalogImporter(
    this._database, {
    CatalogDataValidator? validator,
    DuplicateDetector? duplicateDetector,
  })  : _validator = validator ?? const CatalogDataValidator(),
        _duplicateDetector = duplicateDetector ?? const DuplicateDetector();

  Future<CatalogImportSummary> importFromJson(String jsonStr) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonStr);
    } on FormatException catch (e) {
      throw CatalogImportException('Bozuk mineral JSON verisi: ${e.message}');
    }
    if (decoded is! List) {
      throw const CatalogImportException(
          'Mineral JSON verisi liste olmalıdır.');
    }
    final rows = decoded
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    return MaterialCatalogImportSupport.importMaps(
      database: _database,
      validator: _validator,
      duplicateDetector: _duplicateDetector,
      rawRows: rows,
      expectRock: false,
    );
  }

  Future<CatalogImportSummary> importFromCsv(String csvStr) async {
    final rows = CsvTableParser.parseToMaps(csvStr)
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    return MaterialCatalogImportSupport.importMaps(
      database: _database,
      validator: _validator,
      duplicateDetector: _duplicateDetector,
      rawRows: rows,
      expectRock: false,
    );
  }
}
