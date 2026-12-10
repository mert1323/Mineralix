import 'package:sqflite/sqflite.dart';
import '../../database/mineral_database.dart';
import '../mineral_sync_service.dart';

/// Coordinates catalog version metadata and sync_history logging alongside
/// existing [MineralSyncService] without duplicating sync transport logic.
class CatalogSyncService {
  final MineralDatabase _database;
  final MineralSyncService _mineralSyncService;

  CatalogSyncService({
    required MineralDatabase database,
    required MineralSyncService mineralSyncService,
  })  : _database = database,
        _mineralSyncService = mineralSyncService;

  Future<SyncResult> syncCatalog({String? targetCatalogVersion}) async {
    final startedAt = DateTime.now().toUtc().toIso8601String();
    final result = await _mineralSyncService.sync();
    final finishedAt = DateTime.now().toUtc().toIso8601String();

    final db = await _database.database;
    await db.insert('sync_history', {
      'sync_type': 'remote_catalog_sync',
      'status': result.status.name,
      'added_count': result.addedCount,
      'updated_count': result.updatedCount,
      'error_summary': result.isSuccess ? null : result.message,
      'started_at': startedAt,
      'finished_at': finishedAt,
    });

    if (result.isSuccess && targetCatalogVersion != null) {
      final count = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM geological_materials'),
          ) ??
          0;
      await db.insert(
        'catalog_versions',
        {
          'version_code': targetCatalogVersion,
          'schema_version': MineralDatabase.schemaVersion,
          'source_summary': 'Remote catalog sync',
          'record_count': count,
          'applied_at': finishedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    return result;
  }
}
