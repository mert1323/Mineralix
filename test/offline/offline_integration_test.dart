import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/database/mineral_database.dart';
import 'package:mineralix/models/mineral.dart';
import 'package:mineralix/models/physical_criteria.dart';
import 'package:mineralix/providers/identify_provider.dart';
import 'package:mineralix/providers/mineral_provider.dart';
import 'package:mineralix/repositories/mineral_repository.dart';
import 'package:mineralix/screens/guide_screen.dart';
import 'package:mineralix/services/identification_engine.dart';
import 'package:mineralix/services/local_mineral_data_source.dart';
import 'package:mineralix/services/mineral_sync_service.dart';
import 'package:mineralix/services/remote_mineral_data_source.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FailingRemoteDataSource extends RemoteMineralDataSource {
  @override
  Future<List<Mineral>> fetchUpdates() async {
    throw const RemoteDataException(
      RemoteErrorType.offline,
      'İnternet bağlantısı yok',
    );
  }
}

void main() {
  sqfliteFfiInit();

  Future<MineralRepository> buildOfflineRepo() async {
    final jsonStr = await File('assets/minerals_db.json').readAsString();
    final db = MineralDatabase(
      dbPath: inMemoryDatabasePath,
      databaseFactory: databaseFactoryFfi,
    );
    final local = LocalMineralDataSource(
      database: db,
      assetLoader: (_) async => jsonStr,
      seedVersion: 1,
    );
    return MineralRepository(
      localDataSource: local,
      syncService: MineralSyncService(
        localDataSource: local,
        remoteDataSource: _FailingRemoteDataSource(),
      ),
    );
  }

  group('Offline integration tests', () {
    testWidgets('Mineral & rock list opens and searches offline in GuideScreen',
        (tester) async {
      final provider = await tester.runAsync(() async {
        final repo = await buildOfflineRepo();
        final p = MineralProvider(repository: repo, autoInit: false);
        await p.initData();
        return p;
      });
      expect(provider, isNotNull);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider!),
            ChangeNotifierProvider(create: (_) => IdentifyProvider()),
          ],
          child: const MaterialApp(home: GuideScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(provider.minerals.length, greaterThanOrEqualTo(50));
      expect(find.textContaining('Altın'), findsWidgets);

      // Search offline by Turkish name
      await tester.enterText(find.byType(SearchBar), 'Kuvars');
      await tester.pumpAndSettle();
      expect(find.textContaining('Kuvars'), findsWidgets);

      // Search offline by international name
      await tester.enterText(find.byType(SearchBar), 'Granite');
      await tester.pumpAndSettle();
      expect(provider.minerals.any((m) => m.name == 'Granite'), isTrue);
      expect(find.textContaining('Granit'), findsWidgets);

      // Failed remote sync keeps offline list intact with clear status message
      final syncResult = await tester.runAsync(() => provider.syncWithRemote());
      await tester.pumpAndSettle();
      expect(syncResult?.status, SyncStatus.offline);
      expect(provider.minerals.any((m) => m.name == 'Granite'), isTrue);
      expect(find.textContaining('İnternet bağlantısı yok'), findsWidgets);
    });

    test('Offline physical identification works via SQLite repository',
        () async {
      final repo = await buildOfflineRepo();
      final engine = IdentificationEngine(repository: repo);

      final output = await engine.identify(
        criteria: const PhysicalCriteria(
          hardnessTest: HardnessTestResult.scratchesGlass,
          luster: 'Metallic',
          magneticBehavior: MagneticBehavior.magnetic,
        ),
      );

      expect(output.results, isNotEmpty);
      expect(output.results.first.mineral.name, 'Magnetite');

      // Ensure remote sync failure does not break repository queries
      final sync = await repo.syncWithRemote();
      expect(sync.status, SyncStatus.offline);
      final after = await repo.getAllMinerals();
      expect(after.length, greaterThanOrEqualTo(50));
    });
  });
}
