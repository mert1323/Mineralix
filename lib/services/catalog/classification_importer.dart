import 'dart:convert';
import '../../database/mineral_database.dart';
import '../../models/classification_node.dart';
import '../../utils/catalog_text_normalizer.dart';
import '../../utils/csv_table_parser.dart';
import 'catalog_data_validator.dart';

class CatalogImportSummary {
  final int inserted;
  final int updated;
  final int skipped;

  const CatalogImportSummary({
    required this.inserted,
    required this.updated,
    this.skipped = 0,
  });
}

class CatalogImportException implements Exception {
  final String message;

  const CatalogImportException(this.message);

  @override
  String toString() => message;
}

/// Transactional, idempotent JSON/CSV importer for mineral and rock
/// classification hierarchies.
class ClassificationImporter {
  final MineralDatabase _database;
  final CatalogDataValidator _validator;

  ClassificationImporter(
    this._database, {
    CatalogDataValidator? validator,
  }) : _validator = validator ?? const CatalogDataValidator();

  Future<CatalogImportSummary> importFromJson(
    String jsonStr, {
    required ClassificationDomain domain,
  }) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonStr);
    } on FormatException catch (e) {
      throw CatalogImportException(
          'Bozuk JSON sınıflandırma verisi: ${e.message}');
    }

    if (decoded is! List) {
      throw const CatalogImportException(
        'Sınıflandırma JSON verisi bir liste olmalıdır.',
      );
    }

    final rows = decoded
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    return _importMaps(rows, domain: domain);
  }

  Future<CatalogImportSummary> importFromCsv(
    String csvStr, {
    required ClassificationDomain domain,
  }) async {
    final rows = CsvTableParser.parseToMaps(csvStr)
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    return _importMaps(rows, domain: domain);
  }

  Future<CatalogImportSummary> _importMaps(
    List<Map<String, dynamic>> rawRows, {
    required ClassificationDomain domain,
  }) async {
    if (rawRows.isEmpty) {
      return const CatalogImportSummary(inserted: 0, updated: 0);
    }

    final validated = <(ClassificationNode, String?)>[];
    for (final raw in rawRows) {
      final outcome = _validator.validateClassificationMap(raw, domain: domain);
      if (!outcome.isValid) {
        throw CatalogImportException(outcome.errors.join(' '));
      }
      final parentSlugRaw =
          (raw['parent_slug'] ?? raw['parentSlug'])?.toString().trim();
      final parentSlug = parentSlugRaw != null && parentSlugRaw.isNotEmpty
          ? CatalogTextNormalizer.toSlug(parentSlugRaw)
          : null;
      validated.add((outcome.value!, parentSlug));
    }

    final db = await _database.database;
    final table = domain.tableName;
    int inserted = 0;
    int updated = 0;

    await db.transaction((txn) async {
      for (final item in validated) {
        final node = item.$1;
        final parentSlug = item.$2;
        int? parentId;

        if (parentSlug != null) {
          final parentRows = await txn.query(
            table,
            columns: ['id'],
            where: 'slug = ?',
            whereArgs: [parentSlug],
            limit: 1,
          );
          if (parentRows.isEmpty) {
            throw CatalogImportException(
              'Üst sınıf bulunamadı (parent_slug: $parentSlug).',
            );
          }
          parentId = parentRows.first['id'] as int;
        }

        final existing = await txn.query(
          table,
          columns: ['id'],
          where: 'slug = ?',
          whereArgs: [node.slug],
          limit: 1,
        );

        final now = DateTime.now().toUtc().toIso8601String();
        final data = <String, Object?>{
          'name': node.name,
          'name_tr': node.nameTr,
          'slug': node.slug,
          'parent_id': parentId,
          'description': node.description,
          'classification_system': node.classificationSystem,
          if (domain == ClassificationDomain.rock) 'version': node.version,
          'source_id': node.sourceId,
          'sort_order': node.sortOrder,
          'is_active': node.isActive ? 1 : 0,
          'updated_at': now,
        };

        if (existing.isEmpty) {
          await txn.insert(table, {
            ...data,
            'created_at': now,
          });
          inserted++;
        } else {
          final existingId = existing.first['id'] as int;
          if (parentId == existingId) {
            throw CatalogImportException(
              'Sınıf kendi üst sınıfı olamaz (${node.slug}).',
            );
          }
          await txn.update(
            table,
            data,
            where: 'id = ?',
            whereArgs: [existingId],
          );
          updated++;
        }
      }
    });

    return CatalogImportSummary(inserted: inserted, updated: updated);
  }
}
