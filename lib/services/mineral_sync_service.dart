import '../database/mineral_database.dart';
import 'local_mineral_data_source.dart';
import 'remote_mineral_data_source.dart';

enum SyncStatus {
  updated,
  upToDate,
  offline,
  failed,
}

class SyncResult {
  final SyncStatus status;
  final int addedCount;
  final int updatedCount;
  final String message;

  const SyncResult({
    required this.status,
    this.addedCount = 0,
    this.updatedCount = 0,
    required this.message,
  });

  bool get isSuccess =>
      status == SyncStatus.updated || status == SyncStatus.upToDate;
}

/// Coordinates safe incremental updates from remote sources into SQLite.
class MineralSyncService {
  final LocalMineralDataSource _localDataSource;
  final RemoteMineralDataSource _remoteDataSource;

  MineralSyncService({
    required LocalMineralDataSource localDataSource,
    required RemoteMineralDataSource remoteDataSource,
  })  : _localDataSource = localDataSource,
        _remoteDataSource = remoteDataSource;

  Future<SyncResult> sync() async {
    try {
      await _localDataSource.ensureInitialized();
    } on MineralDatabaseException catch (e) {
      return SyncResult(
        status: SyncStatus.failed,
        message: 'Yerel veri tabanı açılamadı: ${e.message}',
      );
    }

    try {
      final remoteRecords = await _remoteDataSource.fetchUpdates();
      if (remoteRecords.isEmpty) {
        return const SyncResult(
          status: SyncStatus.upToDate,
          message: 'Yerel veri tabanı güncel.',
        );
      }

      final upsertResult = await _localDataSource.saveAll(remoteRecords);
      await _localDataSource.setLastSyncInfo(
        timestamp: DateTime.now().toUtc(),
        status: 'ok',
      );

      if (upsertResult.inserted == 0 && upsertResult.updated == 0) {
        return const SyncResult(
          status: SyncStatus.upToDate,
          message: 'Yeni güncelleme bulunmadı. Yerel kayıtlar güncel.',
        );
      }

      return SyncResult(
        status: SyncStatus.updated,
        addedCount: upsertResult.inserted,
        updatedCount: upsertResult.updated,
        message:
            '${upsertResult.inserted} yeni kayıt eklendi, ${upsertResult.updated} kayıt güncellendi.',
      );
    } on RemoteDataException catch (e) {
      final isOffline = e.type == RemoteErrorType.offline ||
          e.type == RemoteErrorType.timeout;
      return SyncResult(
        status: isOffline ? SyncStatus.offline : SyncStatus.failed,
        message: isOffline
            ? 'İnternet bağlantısı yok veya sunucu yanıt vermiyor. Çevrimdışı verilerle devam ediliyor.'
            : 'Senkronizasyon tamamlanamadı (${e.message}). Yerel veriler korundu.',
      );
    } catch (_) {
      return const SyncResult(
        status: SyncStatus.failed,
        message:
            'Senkronizasyon sırasında beklenmeyen bir hata oluştu. Yerel veriler korundu.',
      );
    }
  }
}
