import 'package:flutter/services.dart' show rootBundle;
import '../database/catalog_dao.dart';
import '../database/mineral_database.dart';
import '../models/catalog_material.dart';
import '../models/classification_node.dart';
import '../models/mineral.dart';

typedef AssetStringLoader = Future<String> Function(String path);

/// Local SQLite-backed data source with safe JSON seeding on first launch.
class LocalMineralDataSource {
  static const String defaultAssetPath = 'assets/minerals_db.json';
  static const int currentSeedVersion = 1;

  final MineralDatabase _database;
  final AssetStringLoader _assetLoader;
  final String _seedAssetPath;
  final int _seedVersion;
  late final CatalogDao _catalogDao;

  bool _initialized = false;
  Future<void>? _initializing;

  LocalMineralDataSource({
    MineralDatabase? database,
    AssetStringLoader? assetLoader,
    String seedAssetPath = defaultAssetPath,
    int seedVersion = currentSeedVersion,
  })  : _database = database ?? MineralDatabase(),
        _assetLoader = assetLoader ?? rootBundle.loadString,
        _seedAssetPath = seedAssetPath,
        _seedVersion = seedVersion {
    _catalogDao = CatalogDao(_database);
  }

  MineralDatabase get database => _database;
  CatalogDao get catalogDao => _catalogDao;

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    if (_initializing != null) return _initializing!;

    _initializing = _initializeInternal();
    try {
      await _initializing!;
      _initialized = true;
    } finally {
      _initializing = null;
    }
  }

  Future<void> _initializeInternal() async {
    await _database.database;
    final existingVersion = int.tryParse(
      (await _database.getMetadata('seed_version')) ?? '',
    );
    final existingCount = await _database.count();

    if (existingVersion == _seedVersion && existingCount > 0) {
      return;
    }

    final jsonStr = await _assetLoader(_seedAssetPath);
    await _database.seedFromJsonString(jsonStr, seedVersion: _seedVersion);
  }

  Future<List<Mineral>> getAll({
    String? query,
    MaterialType? materialType,
    String? category,
    VerificationStatus? verificationStatus,
  }) async {
    await ensureInitialized();
    return _database.queryMinerals(
      query: query,
      materialType: materialType,
      category: category,
      verificationStatus: verificationStatus,
    );
  }

  Future<Mineral?> getById(int id) async {
    await ensureInitialized();
    return _database.getById(id);
  }

  Future<List<String>> getCategories({MaterialType? materialType}) async {
    await ensureInitialized();
    return _database.getCategories(materialType: materialType);
  }

  Future<List<ClassificationNode>> getMineralClassifications({
    int? parentId,
    bool rootOnly = false,
  }) async {
    await ensureInitialized();
    return _catalogDao.getClassifications(
      ClassificationDomain.mineral,
      parentId: parentId,
      rootOnly: rootOnly,
    );
  }

  Future<List<ClassificationNode>> getRockClassifications({
    int? parentId,
    bool rootOnly = false,
  }) async {
    await ensureInitialized();
    return _catalogDao.getClassifications(
      ClassificationDomain.rock,
      parentId: parentId,
      rootOnly: rootOnly,
    );
  }

  Future<CatalogPageResult<GeologicalMaterial>> queryCatalogMaterials({
    String? query,
    GeologicalMaterialType? materialType,
    int? mineralClassificationId,
    int? rockClassificationId,
    CatalogVerificationStatus? verificationStatus,
    int limit = 50,
    int offset = 0,
  }) async {
    await ensureInitialized();
    return _catalogDao.queryMaterials(
      query: query,
      materialType: materialType,
      mineralClassificationId: mineralClassificationId,
      rockClassificationId: rockClassificationId,
      verificationStatus: verificationStatus,
      limit: limit,
      offset: offset,
    );
  }

  Future<UpsertResult> saveAll(List<Mineral> records) async {
    await ensureInitialized();
    return _database.upsertMinerals(records, isSeedData: false);
  }

  Future<int> count() async {
    await ensureInitialized();
    return _database.count();
  }

  Future<String?> getLastSyncAt() async {
    await ensureInitialized();
    return _database.getMetadata('last_sync_at');
  }

  Future<void> setLastSyncInfo({
    required DateTime timestamp,
    required String status,
  }) async {
    await ensureInitialized();
    await _database.setMetadata('last_sync_at', timestamp.toIso8601String());
    await _database.setMetadata('last_sync_status', status);
  }
}
