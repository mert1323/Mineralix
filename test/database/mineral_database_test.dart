import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/database/mineral_database.dart';
import 'package:mineralix/models/mineral.dart';
import 'package:mineralix/repositories/mineral_repository.dart';
import 'package:mineralix/services/local_mineral_data_source.dart';
import 'package:mineralix/services/mineral_sync_service.dart';
import 'package:mineralix/services/remote_mineral_data_source.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeRemoteDataSource extends RemoteMineralDataSource {
  final Future<List<Mineral>> Function() handler;

  _FakeRemoteDataSource(this.handler);

  @override
  Future<List<Mineral>> fetchUpdates() => handler();
}

void main() {
  sqfliteFfiInit();

  const sampleJson = '''
[
  {
    "id": 1,
    "name": "Quartz",
    "nameTr": "Kuvars",
    "alternativeNames": ["Silis", "Kristal Kuvars"],
    "materialType": "mineral",
    "category": "Silikatlar",
    "chemicalFormula": "SiO2",
    "hardnessMin": 7.0,
    "hardnessMax": 7.0,
    "luster": "Vitreous",
    "colors": ["beyaz", "şeffaf"],
    "magneticBehavior": "nonMagnetic",
    "verificationStatus": "verified"
  },
  {
    "id": 2,
    "name": "Granite",
    "nameTr": "Granit",
    "alternativeNames": ["Magmatik Granit"],
    "materialType": "rock",
    "category": "Magmatik Kayaçlar",
    "hardnessMin": 6.0,
    "hardnessMax": 7.0,
    "colors": ["gri", "pembe"],
    "magneticBehavior": "nonMagnetic",
    "verificationStatus": "verified"
  },
  {
    "id": 3,
    "name": "Quartz",
    "nameTr": "Kuvars Kopya",
    "materialType": "mineral",
    "category": "Silikatlar"
  }
]
''';

  Future<MineralDatabase> createInMemoryDb() async {
    return MineralDatabase(
      dbPath: inMemoryDatabasePath,
      databaseFactory: databaseFactoryFfi,
    );
  }

  group('MineralDatabase and Repository tests', () {
    test('Initial setup seeds SQLite from JSON and avoids re-seeding',
        () async {
      final db = await createInMemoryDb();
      addTearDown(db.close);

      final firstSeed = await db.seedFromJsonString(sampleJson, seedVersion: 1);
      expect(firstSeed.alreadySeeded, isFalse);
      // Quartz duplicate in JSON should be deduplicated (Quartz + Granite = 2)
      expect(await db.count(), 2);

      final secondSeed =
          await db.seedFromJsonString(sampleJson, seedVersion: 1);
      expect(secondSeed.alreadySeeded, isTrue);
      expect(secondSeed.inserted, 0);
      expect(await db.count(), 2);
    });

    test('Duplicate records by name and materialType are prevented on upsert',
        () async {
      final db = await createInMemoryDb();
      addTearDown(db.close);

      await db.seedFromJsonString(sampleJson, seedVersion: 1);
      final result = await db.upsertMinerals([
        const Mineral(
          id: 999,
          name: 'Quartz',
          nameTr: 'Kuvars Güncel',
          materialType: MaterialType.mineral,
          category: 'Silikatlar',
          verificationStatus: VerificationStatus.verified,
        ),
      ]);

      expect(result.inserted, 0);
      expect(result.updated, 1);
      expect(await db.count(), 2);
    });

    test(
        'Search supports Turkish, international, and alternative names offline',
        () async {
      final db = await createInMemoryDb();
      addTearDown(db.close);

      final local = LocalMineralDataSource(
        database: db,
        assetLoader: (_) async => sampleJson,
        seedVersion: 1,
      );

      final byTr = await local.getAll(query: 'Kuvars');
      expect(byTr.map((e) => e.name), ['Quartz']);

      final byEn = await local.getAll(query: 'Granite');
      expect(byEn.map((e) => e.name), ['Granite']);

      final byAlt = await local.getAll(query: 'Silis');
      expect(byAlt.map((e) => e.name), ['Quartz']);
    });

    test('Category and mineral/rock filters work accurately', () async {
      final db = await createInMemoryDb();
      addTearDown(db.close);

      final local = LocalMineralDataSource(
        database: db,
        assetLoader: (_) async => sampleJson,
        seedVersion: 1,
      );

      final rocks = await local.getAll(materialType: MaterialType.rock);
      expect(rocks.length, 1);
      expect(rocks.first.name, 'Granite');

      final minerals = await local.getAll(materialType: MaterialType.mineral);
      expect(minerals.length, 1);
      expect(minerals.first.name, 'Quartz');

      final cats = await local.getCategories(materialType: MaterialType.rock);
      expect(cats, ['Magmatik Kayaçlar']);
    });

    test('Update preserves existing records when sync adds new ones', () async {
      final db = await createInMemoryDb();
      addTearDown(db.close);

      final local = LocalMineralDataSource(
        database: db,
        assetLoader: (_) async => sampleJson,
        seedVersion: 1,
      );
      final remote = _FakeRemoteDataSource(() async => [
            const Mineral(
              id: 50,
              name: 'Pyrite',
              nameTr: 'Pirit',
              materialType: MaterialType.mineral,
              category: 'Sülfürler',
              chemicalFormula: 'FeS2',
              verificationStatus: VerificationStatus.verified,
            ),
          ]);
      final repo = MineralRepository(
        localDataSource: local,
        syncService: MineralSyncService(
          localDataSource: local,
          remoteDataSource: remote,
        ),
      );

      final initial = await repo.getAllMinerals();
      expect(initial.length, 2);

      final sync = await repo.syncWithRemote();
      expect(sync.status, SyncStatus.updated);
      expect(sync.addedCount, 1);

      final afterSync = await repo.getAllMinerals();
      expect(afterSync.length, 3);
      expect(afterSync.any((m) => m.name == 'Granite'), isTrue);
      expect(afterSync.any((m) => m.name == 'Pyrite'), isTrue);
    });

    test(
        'Offline / API failure leaves local SQLite data intact with clear message',
        () async {
      final db = await createInMemoryDb();
      addTearDown(db.close);

      final local = LocalMineralDataSource(
        database: db,
        assetLoader: (_) async => sampleJson,
        seedVersion: 1,
      );
      final remote = _FakeRemoteDataSource(() async {
        throw const RemoteDataException(
          RemoteErrorType.offline,
          'İnternet yok',
        );
      });
      final repo = MineralRepository(
        localDataSource: local,
        syncService: MineralSyncService(
          localDataSource: local,
          remoteDataSource: remote,
        ),
      );

      final sync = await repo.syncWithRemote();
      expect(sync.status, SyncStatus.offline);
      expect(sync.message, contains('Çevrimdışı'));

      final offlineItems = await repo.getAllMinerals();
      expect(offlineItems.length, 2);
    });

    test(
        'Corrupt JSON throws MineralDatabaseException instead of crashing silently',
        () async {
      final db = await createInMemoryDb();
      addTearDown(db.close);

      await expectLater(
        () => db.seedFromJsonString('{corrupt json', seedVersion: 1),
        throwsA(isA<MineralDatabaseException>()),
      );

      // Partial corrupt item inside valid JSON list is skipped safely
      final partialJson = jsonEncode([
        {'id': 1, 'name': 'Calcite', 'nameTr': 'Kalsit'},
        {'id': 'bad', 'name': ''},
      ]);
      final res = await db.seedFromJsonString(partialJson, seedVersion: 1);
      expect(res.inserted, 1);
      expect(res.skippedInvalid, 1);
    });
  });
}
