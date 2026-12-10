import '../models/catalog_material.dart';
import '../models/classification_node.dart';
import '../models/mineral.dart';
import '../services/catalog/catalog_sync_service.dart';
import '../services/local_mineral_data_source.dart';
import '../services/mineral_sync_service.dart';
import '../services/remote_mineral_data_source.dart';

/// Offline-first repository separating UI/providers from SQLite and network details.
class MineralRepository {
  final LocalMineralDataSource _localDataSource;
  final CatalogSyncService _catalogSyncService;

  MineralRepository._({
    required LocalMineralDataSource localDataSource,
    required CatalogSyncService catalogSyncService,
  })  : _localDataSource = localDataSource,
        _catalogSyncService = catalogSyncService;

  factory MineralRepository({
    LocalMineralDataSource? localDataSource,
    RemoteMineralDataSource? remoteDataSource,
    MineralSyncService? syncService,
    CatalogSyncService? catalogSyncService,
  }) {
    final local = localDataSource ?? LocalMineralDataSource();
    final mineralSync = syncService ??
        MineralSyncService(
          localDataSource: local,
          remoteDataSource: remoteDataSource ?? RemoteMineralDataSource(),
        );
    final catSync = catalogSyncService ??
        CatalogSyncService(
          database: local.database,
          mineralSyncService: mineralSync,
        );
    return MineralRepository._(
      localDataSource: local,
      catalogSyncService: catSync,
    );
  }

  LocalMineralDataSource get localDataSource => _localDataSource;

  /// Always reads from local SQLite database first.
  Future<List<Mineral>> getAllMinerals({
    String? query,
    MaterialType? materialType,
    String? category,
    VerificationStatus? verificationStatus,
  }) {
    return _localDataSource.getAll(
      query: query,
      materialType: materialType,
      category: category,
      verificationStatus: verificationStatus,
    );
  }

  Future<Mineral?> getById(int id) {
    return _localDataSource.getById(id);
  }

  Future<List<String>> getCategories({MaterialType? materialType}) {
    return _localDataSource.getCategories(materialType: materialType);
  }

  Future<int> getRecordCount() {
    return _localDataSource.count();
  }

  Future<List<ClassificationNode>> getMineralClassifications({
    int? parentId,
    bool rootOnly = false,
  }) {
    return _localDataSource.getMineralClassifications(
      parentId: parentId,
      rootOnly: rootOnly,
    );
  }

  Future<List<ClassificationNode>> getRockClassifications({
    int? parentId,
    bool rootOnly = false,
  }) {
    return _localDataSource.getRockClassifications(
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
  }) {
    return _localDataSource.queryCatalogMaterials(
      query: query,
      materialType: materialType,
      mineralClassificationId: mineralClassificationId,
      rockClassificationId: rockClassificationId,
      verificationStatus: verificationStatus,
      limit: limit,
      offset: offset,
    );
  }

  Future<List<MaterialNameEntry>> getMaterialNames(int materialId) async {
    await _localDataSource.ensureInitialized();
    return _localDataSource.catalogDao.getMaterialNames(materialId);
  }

  Future<List<MaterialRelationship>> getRelationships(int materialId) async {
    await _localDataSource.ensureInitialized();
    return _localDataSource.catalogDao.getRelationships(materialId);
  }

  Future<MineralDetail?> getMineralDetail(int materialId) async {
    await _localDataSource.ensureInitialized();
    return _localDataSource.catalogDao.getMineralDetail(materialId);
  }

  Future<RockDetail?> getRockDetail(int materialId) async {
    await _localDataSource.ensureInitialized();
    return _localDataSource.catalogDao.getRockDetail(materialId);
  }

  Future<List<MaterialSourceRecord>> getSourceRecords(int materialId) async {
    await _localDataSource.ensureInitialized();
    return _localDataSource.catalogDao.getSourceRecords(materialId);
  }

  /// Checks remote updates and saves them locally without breaking offline use.
  Future<SyncResult> syncWithRemote() {
    return _catalogSyncService.syncCatalog();
  }
}
