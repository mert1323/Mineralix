import '../models/mineral.dart';
import '../services/local_mineral_data_source.dart';
import '../services/mineral_sync_service.dart';
import '../services/remote_mineral_data_source.dart';

/// Offline-first repository separating UI/providers from SQLite and network details.
class MineralRepository {
  final LocalMineralDataSource _localDataSource;
  final MineralSyncService _syncService;

  MineralRepository({
    LocalMineralDataSource? localDataSource,
    RemoteMineralDataSource? remoteDataSource,
    MineralSyncService? syncService,
  })  : _localDataSource = localDataSource ?? LocalMineralDataSource(),
        _syncService = syncService ??
            MineralSyncService(
              localDataSource: localDataSource ?? LocalMineralDataSource(),
              remoteDataSource: remoteDataSource ?? RemoteMineralDataSource(),
            );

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

  /// Checks remote updates and saves them locally without breaking offline use.
  Future<SyncResult> syncWithRemote() {
    return _syncService.sync();
  }
}
