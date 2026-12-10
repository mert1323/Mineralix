import 'package:sqflite/sqflite.dart';
import '../../models/catalog_material.dart';
import '../../utils/catalog_text_normalizer.dart';

/// Resolves existing catalog records idempotently by source record identifier,
/// stable slug, or normalized (name, material_type) pair.
class DuplicateDetector {
  const DuplicateDetector();

  Future<int?> findExistingMaterialId(
    DatabaseExecutor db, {
    required String slug,
    required String name,
    required GeologicalMaterialType materialType,
    int? sourceId,
    String? sourceRecordIdentifier,
  }) async {
    if (sourceId != null &&
        sourceRecordIdentifier != null &&
        sourceRecordIdentifier.trim().isNotEmpty) {
      final bySource = await db.query(
        'material_source_records',
        columns: ['material_id'],
        where: 'source_id = ? AND source_record_identifier = ?',
        whereArgs: [sourceId, sourceRecordIdentifier.trim()],
        limit: 1,
      );
      if (bySource.isNotEmpty) {
        return bySource.first['material_id'] as int;
      }
    }

    final bySlug = await db.query(
      'geological_materials',
      columns: ['id'],
      where: 'slug = ?',
      whereArgs: [slug],
      limit: 1,
    );
    if (bySlug.isNotEmpty) {
      return bySlug.first['id'] as int;
    }

    final normName = CatalogTextNormalizer.normalizeForSearch(name);
    final byNameAndType = await db.query(
      'geological_materials',
      columns: ['id'],
      where: 'normalized_name = ? AND material_type = ?',
      whereArgs: [normName, materialType.dbValue],
      limit: 1,
    );
    if (byNameAndType.isNotEmpty) {
      return byNameAndType.first['id'] as int;
    }

    return null;
  }
}
