import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/catalog_material.dart';
import '../models/classification_node.dart';
import '../utils/catalog_text_normalizer.dart';
import 'mineral_database.dart';

class CatalogValidationException implements Exception {
  final String message;

  const CatalogValidationException(this.message);

  @override
  String toString() => message;
}

/// Database-level DAO for geological materials, separate mineral/rock
/// classification trees, relationships, multilingual names, and sources.
class CatalogDao {
  final MineralDatabase _database;

  CatalogDao(this._database);

  Future<List<ClassificationNode>> getClassifications(
    ClassificationDomain domain, {
    int? parentId,
    bool rootOnly = false,
    bool activeOnly = true,
  }) async {
    final db = await _database.database;
    final where = <String>[];
    final args = <Object?>[];

    if (rootOnly) {
      where.add('parent_id IS NULL');
    } else if (parentId != null) {
      where.add('parent_id = ?');
      args.add(parentId);
    }

    if (activeOnly) {
      where.add('is_active = 1');
    }

    final rows = await db.query(
      domain.tableName,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'sort_order ASC, name_tr COLLATE NOCASE ASC',
    );

    return rows.map((r) => ClassificationNode.fromMap(r, domain)).toList();
  }

  Future<ClassificationNode?> getClassificationBySlug(
    ClassificationDomain domain,
    String slug,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      domain.tableName,
      where: 'slug = ?',
      whereArgs: [slug],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ClassificationNode.fromMap(rows.first, domain);
  }

  /// Inserts a classification node after verifying parent FK and preventing cycles.
  Future<int> insertClassification(ClassificationNode node) async {
    final db = await _database.database;
    final table = node.domain.tableName;

    if (node.slug.trim().isEmpty ||
        node.name.trim().isEmpty ||
        node.nameTr.trim().isEmpty) {
      throw const CatalogValidationException(
        'Sınıflandırma adı ve slug boş olamaz.',
      );
    }

    if (node.parentId != null) {
      if (node.id != null && node.parentId == node.id) {
        throw const CatalogValidationException(
          'Bir sınıflandırma kendi üst grubu olamaz.',
        );
      }
      final parentRows = await db.query(
        table,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [node.parentId],
        limit: 1,
      );
      if (parentRows.isEmpty) {
        throw CatalogValidationException(
          'Geçersiz üst sınıf referansı (parent_id=${node.parentId}).',
        );
      }
      if (node.id != null) {
        await _ensureNoClassificationCycle(db, table, node.id!, node.parentId!);
      }
    }

    final map = <String, Object?>{
      if (node.id != null) 'id': node.id,
      'name': node.name.trim(),
      'name_tr': node.nameTr.trim(),
      'slug': node.slug.trim(),
      'parent_id': node.parentId,
      'description': node.description,
      'classification_system': node.classificationSystem,
      if (node.domain == ClassificationDomain.rock) 'version': node.version,
      'source_id': node.sourceId,
      'sort_order': node.sortOrder,
      'is_active': node.isActive ? 1 : 0,
      'created_at': node.createdAt.toIso8601String(),
      'updated_at': node.updatedAt.toIso8601String(),
    };

    try {
      return await db.insert(table, map);
    } on DatabaseException catch (e) {
      throw CatalogValidationException('Sınıflandırma eklenemedi: $e');
    }
  }

  /// Database-level paginated query across English, Turkish, alternative, and
  /// normalized names, plus mineral/rock classification subtrees.
  Future<CatalogPageResult<GeologicalMaterial>> queryMaterials({
    String? query,
    GeologicalMaterialType? materialType,
    int? mineralClassificationId,
    int? rockClassificationId,
    CatalogVerificationStatus? verificationStatus,
    bool activeOnly = true,
    bool includeSubclassifications = true,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _database.database;
    final where = <String>[];
    final args = <Object?>[];

    if (activeOnly) {
      where.add("gm.status = 'active'");
    }
    if (materialType != null) {
      where.add('gm.material_type = ?');
      args.add(materialType.dbValue);
    }
    if (verificationStatus != null) {
      where.add('gm.verification_status = ?');
      args.add(verificationStatus.dbValue);
    }

    if (mineralClassificationId != null) {
      final ids = includeSubclassifications
          ? await _collectDescendantClassificationIds(
              db,
              ClassificationDomain.mineral.tableName,
              mineralClassificationId,
            )
          : [mineralClassificationId];
      final placeholders = List.filled(ids.length, '?').join(',');
      where.add('gm.mineral_classification_id IN ($placeholders)');
      args.addAll(ids);
    }

    if (rockClassificationId != null) {
      final ids = includeSubclassifications
          ? await _collectDescendantClassificationIds(
              db,
              ClassificationDomain.rock.tableName,
              rockClassificationId,
            )
          : [rockClassificationId];
      final placeholders = List.filled(ids.length, '?').join(',');
      where.add('gm.rock_classification_id IN ($placeholders)');
      args.addAll(ids);
    }

    if (query != null && query.trim().isNotEmpty) {
      final norm = CatalogTextNormalizer.normalizeForSearch(query);
      where.add('''(
        gm.normalized_name LIKE ?
        OR gm.normalized_name_tr LIKE ?
        OR gm.slug LIKE ?
        OR EXISTS (
          SELECT 1 FROM material_names mn
          WHERE mn.material_id = gm.id AND mn.normalized_name LIKE ?
        )
      )''');
      args.addAll(['%$norm%', '%$norm%', '%$norm%', '%$norm%']);
    }

    final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';

    final countRows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM geological_materials gm $whereSql',
      args,
    );
    final totalCount = Sqflite.firstIntValue(countRows) ?? 0;

    final dataRows = await db.rawQuery(
      '''
      SELECT gm.*
      FROM geological_materials gm
      $whereSql
      ORDER BY COALESCE(gm.name_tr, gm.name) COLLATE NOCASE ASC
      LIMIT ? OFFSET ?
      ''',
      [...args, limit, offset],
    );

    return CatalogPageResult(
      items: dataRows.map(GeologicalMaterial.fromMap).toList(),
      totalCount: totalCount,
      limit: limit,
      offset: offset,
    );
  }

  Future<GeologicalMaterial?> getMaterialById(int id) async {
    final db = await _database.database;
    final rows = await db.query(
      'geological_materials',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return GeologicalMaterial.fromMap(rows.first);
  }

  Future<GeologicalMaterial?> getMaterialBySlug(String slug) async {
    final db = await _database.database;
    final rows = await db.query(
      'geological_materials',
      where: 'slug = ?',
      whereArgs: [slug],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return GeologicalMaterial.fromMap(rows.first);
  }

  Future<MineralDetail?> getMineralDetail(int materialId) async {
    final db = await _database.database;
    final rows = await db.query(
      'mineral_details',
      where: 'material_id = ?',
      whereArgs: [materialId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MineralDetail.fromMap(rows.first);
  }

  Future<RockDetail?> getRockDetail(int materialId) async {
    final db = await _database.database;
    final rows = await db.query(
      'rock_details',
      where: 'material_id = ?',
      whereArgs: [materialId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return RockDetail.fromMap(rows.first);
  }

  Future<List<MaterialNameEntry>> getMaterialNames(int materialId) async {
    final db = await _database.database;
    final rows = await db.query(
      'material_names',
      where: 'material_id = ?',
      whereArgs: [materialId],
      orderBy: 'language_code ASC, name_type ASC',
    );
    return rows.map(MaterialNameEntry.fromMap).toList();
  }

  Future<List<MaterialRelationship>> getRelationships(int materialId) async {
    final db = await _database.database;
    final rows = await db.query(
      'material_relationships',
      where: 'source_material_id = ? OR target_material_id = ?',
      whereArgs: [materialId, materialId],
      orderBy: 'created_at ASC',
    );
    return rows.map(MaterialRelationship.fromMap).toList();
  }

  /// Validates foreign keys, self-references, variety vs synonym rules,
  /// duplicates, and directed hierarchy cycles before inserting a relationship.
  Future<int> addRelationship(MaterialRelationship rel) async {
    final db = await _database.database;

    if (rel.sourceMaterialId == rel.targetMaterialId) {
      throw const CatalogValidationException(
        'Bir materyal kendisiyle ilişkilendirilemez.',
      );
    }

    final srcRows = await db.query(
      'geological_materials',
      columns: ['id', 'material_type'],
      where: 'id = ?',
      whereArgs: [rel.sourceMaterialId],
      limit: 1,
    );
    if (srcRows.isEmpty) {
      throw CatalogValidationException(
        'Kaynak materyal bulunamadı (id=${rel.sourceMaterialId}).',
      );
    }

    final tgtRows = await db.query(
      'geological_materials',
      columns: ['id', 'material_type'],
      where: 'id = ?',
      whereArgs: [rel.targetMaterialId],
      limit: 1,
    );
    if (tgtRows.isEmpty) {
      throw CatalogValidationException(
        'Hedef materyal bulunamadı (id=${rel.targetMaterialId}).',
      );
    }

    final srcType =
        GeologicalMaterialType.tryParse(srcRows.first['material_type']);
    if (srcType == GeologicalMaterialType.mineralVariety &&
        rel.relationshipType == RelationshipType.synonymOf) {
      throw const CatalogValidationException(
        'Bir mineral çeşidi synonym_of olarak kaydedilemez; variety_of kullanılmalıdır.',
      );
    }

    final dup = await db.query(
      'material_relationships',
      columns: ['id'],
      where:
          'source_material_id = ? AND target_material_id = ? AND relationship_type = ?',
      whereArgs: [
        rel.sourceMaterialId,
        rel.targetMaterialId,
        rel.relationshipType.dbValue,
      ],
      limit: 1,
    );
    if (dup.isNotEmpty) {
      throw const CatalogValidationException(
        'Bu ilişki zaten kayıtlı (yinelenen ilişki).',
      );
    }

    if (rel.relationshipType.isHierarchical) {
      await _ensureNoRelationshipCycle(
        db,
        sourceId: rel.sourceMaterialId,
        targetId: rel.targetMaterialId,
      );
    }

    try {
      return await db.insert('material_relationships', {
        'source_material_id': rel.sourceMaterialId,
        'target_material_id': rel.targetMaterialId,
        'relationship_type': rel.relationshipType.dbValue,
        'source_id': rel.sourceId,
        'verification_status': rel.verificationStatus.dbValue,
        'notes': rel.notes,
        'created_at': rel.createdAt.toIso8601String(),
      });
    } on DatabaseException catch (e) {
      throw CatalogValidationException('İlişki kaydedilemedi: $e');
    }
  }

  Future<List<CatalogSource>> getSources() async {
    final db = await _database.database;
    final rows = await db.query('catalog_sources', orderBy: 'id ASC');
    return rows.map(CatalogSource.fromMap).toList();
  }

  Future<List<MaterialSourceRecord>> getSourceRecords(int materialId) async {
    final db = await _database.database;
    final rows = await db.query(
      'material_source_records',
      where: 'material_id = ?',
      whereArgs: [materialId],
    );
    return rows.map(MaterialSourceRecord.fromMap).toList();
  }

  /// Deactivates or deprecates a material instead of hard-deleting it.
  Future<void> deactivateMaterial(
    int materialId, {
    MaterialStatus status = MaterialStatus.deprecated,
  }) async {
    final db = await _database.database;
    await db.update(
      'geological_materials',
      {
        'status': status.dbValue,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [materialId],
    );
  }

  Future<MigrationReport?> getLastMigrationReport() async {
    final raw = await _database.getMetadata('last_migration_report');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return MigrationReport(
        migratedCount: decoded['migratedCount'] as int? ?? 0,
        skippedCount: decoded['skippedCount'] as int? ?? 0,
        ambiguousMappings:
            (decoded['ambiguousMappings'] as List<dynamic>? ?? [])
                .map((e) => e.toString())
                .toList(),
        relationshipNotes:
            (decoded['relationshipNotes'] as List<dynamic>? ?? [])
                .map((e) => e.toString())
                .toList(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _ensureNoClassificationCycle(
    Database db,
    String table,
    int nodeId,
    int newParentId,
  ) async {
    int? cursor = newParentId;
    final visited = <int>{nodeId};
    while (cursor != null) {
      if (!visited.add(cursor)) {
        throw const CatalogValidationException(
          'Sınıflandırma ağacında döngü (cycle) oluşturulamaz.',
        );
      }
      final rows = await db.query(
        table,
        columns: ['parent_id'],
        where: 'id = ?',
        whereArgs: [cursor],
        limit: 1,
      );
      if (rows.isEmpty) break;
      cursor = rows.first['parent_id'] as int?;
    }
  }

  Future<void> _ensureNoRelationshipCycle(
    Database db, {
    required int sourceId,
    required int targetId,
  }) async {
    // Check if targetId already reaches sourceId through hierarchical edges
    final queue = <int>[targetId];
    final visited = <int>{};
    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      if (current == sourceId) {
        throw const CatalogValidationException(
          'Hiyerarşik ilişkilerde döngü (cycle) oluşturulamaz.',
        );
      }
      if (!visited.add(current)) continue;
      final edges = await db.query(
        'material_relationships',
        columns: ['target_material_id', 'relationship_type'],
        where: 'source_material_id = ?',
        whereArgs: [current],
      );
      for (final edge in edges) {
        final type = RelationshipType.tryParse(edge['relationship_type']);
        if (type != null && type.isHierarchical) {
          queue.add(edge['target_material_id'] as int);
        }
      }
    }
  }

  Future<List<int>> _collectDescendantClassificationIds(
    Database db,
    String table,
    int rootId,
  ) async {
    final result = <int>[];
    final queue = <int>[rootId];
    final visited = <int>{};
    while (queue.isNotEmpty) {
      final id = queue.removeAt(0);
      if (!visited.add(id)) continue;
      result.add(id);
      final children = await db.query(
        table,
        columns: ['id'],
        where: 'parent_id = ?',
        whereArgs: [id],
      );
      for (final child in children) {
        queue.add(child['id'] as int);
      }
    }
    return result;
  }
}
