import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/database/catalog_dao.dart';
import 'package:mineralix/database/mineral_database.dart';
import 'package:mineralix/models/catalog_material.dart';
import 'package:mineralix/models/classification_node.dart';
import 'package:mineralix/models/mineral.dart';
import 'package:mineralix/repositories/mineral_repository.dart';
import 'package:mineralix/services/catalog/catalog_sync_service.dart';
import 'package:mineralix/services/catalog/classification_importer.dart';
import 'package:mineralix/services/catalog/mineral_catalog_importer.dart';
import 'package:mineralix/services/catalog/rock_catalog_importer.dart';
import 'package:mineralix/services/local_mineral_data_source.dart';
import 'package:mineralix/services/mineral_sync_service.dart';
import 'package:mineralix/services/remote_mineral_data_source.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _OfflineRemoteSource extends RemoteMineralDataSource {
  @override
  Future<List<Mineral>> fetchUpdates() async {
    throw const RemoteDataException(
      RemoteErrorType.offline,
      'Çevrimdışı test hatası',
    );
  }
}

void main() {
  sqfliteFfiInit();

  Future<MineralDatabase> openInMemoryV2() async {
    return MineralDatabase(
      dbPath: inMemoryDatabasePath,
      databaseFactory: databaseFactoryFfi,
    );
  }

  group('Global Catalog Architecture Tests', () {
    test(
        '1. Fresh v2 database creates all catalog, classification, and source tables',
        () async {
      final dbWrapper = await openInMemoryV2();
      addTearDown(dbWrapper.close);

      final db = await dbWrapper.database;
      final tables = (await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      ))
          .map((r) => r['name'] as String)
          .toSet();

      expect(
        tables,
        containsAll([
          'minerals',
          'db_metadata',
          'geological_materials',
          'mineral_classifications',
          'rock_classifications',
          'mineral_details',
          'rock_details',
          'material_names',
          'material_relationships',
          'catalog_sources',
          'material_source_records',
          'catalog_versions',
          'sync_history',
        ]),
      );

      final dao = CatalogDao(dbWrapper);
      final mineralRoots = await dao
          .getClassifications(ClassificationDomain.mineral, rootOnly: true);
      final rockRoots = await dao.getClassifications(ClassificationDomain.rock,
          rootOnly: true);

      expect(mineralRoots.length, 10);
      expect(rockRoots.length, 3);
      expect((await dao.getSources()).length, greaterThanOrEqualTo(4));
    });

    test(
        '2. Migrates v1 database to v2 without losing existing records or faking verification',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('mineralix_mig_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
      final dbPath = '${tempDir.path}/legacy_v1.db';

      // Create a genuine v1 database with only the legacy `minerals` + `db_metadata` tables
      final v1Db = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE minerals (
                id INTEGER PRIMARY KEY,
                name TEXT NOT NULL,
                name_tr TEXT,
                alternative_names TEXT NOT NULL DEFAULT '[]',
                search_index TEXT NOT NULL,
                material_type TEXT NOT NULL,
                category TEXT,
                chemical_formula TEXT,
                chemical_composition TEXT,
                hardness_min REAL,
                hardness_max REAL,
                luster TEXT,
                colors TEXT NOT NULL DEFAULT '[]',
                streak TEXT,
                magnetic_behavior TEXT NOT NULL,
                cleavage TEXT,
                fracture TEXT,
                specific_gravity_min REAL,
                specific_gravity_max REAL,
                crystal_system TEXT,
                transparency TEXT,
                tenacity TEXT,
                description TEXT,
                description_tr TEXT,
                formation TEXT,
                common_uses TEXT NOT NULL DEFAULT '[]',
                identification_notes TEXT,
                image_url TEXT,
                additional_images TEXT NOT NULL DEFAULT '[]',
                image_source TEXT,
                image_license TEXT,
                source_name TEXT,
                source_url TEXT,
                source_reference TEXT,
                verification_status TEXT NOT NULL,
                last_verified_at TEXT,
                updated_at TEXT,
                mta_slug TEXT,
                mindat_id INTEGER,
                is_local_custom INTEGER NOT NULL DEFAULT 0
              )
            ''');
            await db.execute(
              'CREATE TABLE db_metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
            );
            await db.insert('minerals', {
              'id': 1,
              'name': 'Quartz',
              'name_tr': 'Kuvars',
              'alternative_names': jsonEncode(['Silis', 'Ametist']),
              'search_index': 'quartz kuvars silis ametist',
              'material_type': 'mineral',
              'category': 'Silikatlar',
              'chemical_formula': 'SiO2',
              'magnetic_behavior': 'nonMagnetic',
              'verification_status': 'verified',
            });
            await db.insert('minerals', {
              'id': 2,
              'name': 'Granite',
              'name_tr': 'Granit',
              'alternative_names': '[]',
              'search_index': 'granite granit',
              'material_type': 'rock',
              'category': 'Magmatik Kayaçlar',
              'magnetic_behavior': 'nonMagnetic',
              'verification_status': 'unverified',
            });
            await db.insert('minerals', {
              'id': 3,
              'name': 'Limonite',
              'name_tr': 'Limonit',
              'alternative_names': '[]',
              'search_index': 'limonite limonit',
              'material_type': 'mineral',
              'category': 'Oksitler',
              'magnetic_behavior': 'nonMagnetic',
              'verification_status': 'partiallyVerified',
            });
          },
        ),
      );
      await v1Db.close();

      // Upgrade via MineralDatabase v2
      final v2Wrapper = MineralDatabase(
        dbPath: dbPath,
        databaseFactory: databaseFactoryFfi,
      );
      addTearDown(v2Wrapper.close);

      // Legacy rows intact
      final legacy = await v2Wrapper.queryMinerals();
      expect(legacy.length, 3);
      expect(legacy.map((m) => m.id), containsAll([1, 2, 3]));

      final dao = CatalogDao(v2Wrapper);
      final quartz = await dao.getMaterialBySlug('quartz');
      final granite = await dao.getMaterialBySlug('granite');
      final limonite = await dao.getMaterialBySlug('limonite');
      final amethyst = await dao.getMaterialBySlug('ametist');

      expect(quartz, isNotNull);
      expect(quartz!.legacyMineralId, 1);
      expect(quartz.verificationStatus, CatalogVerificationStatus.verified);

      // Unverified legacy row MUST stay unverified
      expect(granite, isNotNull);
      expect(granite!.materialType, GeologicalMaterialType.rock);
      expect(granite.verificationStatus, CatalogVerificationStatus.unverified);

      // Mineraloid mapped cleanly without deleting legacy row
      expect(limonite, isNotNull);
      expect(limonite!.materialType, GeologicalMaterialType.mineraloid);
      expect(
        limonite.verificationStatus,
        CatalogVerificationStatus.partiallyVerified,
      );

      // Ametist moved to mineral_variety + variety_of relationship (NOT synonym)
      expect(amethyst, isNotNull);
      expect(amethyst!.materialType, GeologicalMaterialType.mineralVariety);
      final quartzRels = await dao.getRelationships(quartz.id!);
      expect(
        quartzRels.any(
          (r) =>
              r.sourceMaterialId == amethyst.id &&
              r.targetMaterialId == quartz.id &&
              r.relationshipType == RelationshipType.varietyOf,
        ),
        isTrue,
      );

      final report = await dao.getLastMigrationReport();
      expect(report, isNotNull);
      expect(report!.migratedCount, 3);
      expect(report.relationshipNotes, isNotEmpty);
    });

    test('3. Mineral class and subclass hierarchy queries include descendants',
        () async {
      final db = await openInMemoryV2();
      addTearDown(db.close);

      final dao = CatalogDao(db);
      final classImporter = ClassificationImporter(db);
      final mineralImporter = MineralCatalogImporter(db);

      await classImporter.importFromJson(
        jsonEncode([
          {
            'name': 'Tectosilicates',
            'name_tr': 'Tektosilikatlar',
            'slug': 'tectosilicates',
            'parent_slug': 'silicates',
            'classification_system': 'Nickel-Strunz',
            'sort_order': 1,
          },
        ]),
        domain: ClassificationDomain.mineral,
      );

      final silicates = await dao.getClassificationBySlug(
          ClassificationDomain.mineral, 'silicates');
      final tectosilicates = await dao.getClassificationBySlug(
        ClassificationDomain.mineral,
        'tectosilicates',
      );
      expect(silicates, isNotNull);
      expect(tectosilicates, isNotNull);
      expect(tectosilicates!.parentId, silicates!.id);

      await mineralImporter.importFromJson(
        jsonEncode([
          {
            'name': 'Albite',
            'name_tr': 'Albit',
            'material_type': 'mineral_species',
            'classification_slug': 'tectosilicates',
            'verification_status': 'unverified',
          },
        ]),
      );

      final underRoot = await dao.queryMaterials(
        mineralClassificationId: silicates.id,
        includeSubclassifications: true,
      );
      expect(underRoot.items.any((m) => m.name == 'Albite'), isTrue);
    });

    test(
        '4. Rock classifications are strictly separated from mineral classifications',
        () async {
      final db = await openInMemoryV2();
      addTearDown(db.close);

      final dao = CatalogDao(db);
      final mineralImporter = MineralCatalogImporter(db);
      final rockImporter = RockCatalogImporter(db);

      final mineralRoots = await dao
          .getClassifications(ClassificationDomain.mineral, rootOnly: true);
      final rockRoots = await dao.getClassifications(ClassificationDomain.rock,
          rootOnly: true);

      expect(
        mineralRoots.any((c) => c.slug == 'igneous-rocks'),
        isFalse,
      );
      expect(
        rockRoots.map((c) => c.slug),
        containsAll(
            ['igneous-rocks', 'sedimentary-rocks', 'metamorphic-rocks']),
      );

      // Mineral importer rejects rocks; Rock importer rejects minerals
      await expectLater(
        () => mineralImporter.importFromJson(
          jsonEncode([
            {'name': 'Gabbro', 'material_type': 'rock'}
          ]),
        ),
        throwsA(isA<CatalogImportException>()),
      );

      await expectLater(
        () => rockImporter.importFromJson(
          jsonEncode([
            {'name': 'Quartz', 'material_type': 'mineral_species'}
          ]),
        ),
        throwsA(isA<CatalogImportException>()),
      );

      await rockImporter.importFromJson(
        jsonEncode([
          {
            'name': 'Diorite',
            'name_tr': 'Diyorit',
            'material_type': 'rock',
            'classification_slug': 'plutonic-igneous-rocks',
            'rock_origin_type': 'plütonik',
            'verification_status': 'unverified',
          },
        ]),
      );

      final igneous = await dao.getClassificationBySlug(
          ClassificationDomain.rock, 'igneous-rocks');
      final igneousRocks = await dao.queryMaterials(
        rockClassificationId: igneous!.id,
        includeSubclassifications: true,
      );
      expect(igneousRocks.items.any((m) => m.name == 'Diorite'), isTrue);
      expect(igneousRocks.items.first.mineralClassificationId, isNull);
    });

    test(
        '5. Nullable and empty detail fields are supported cleanly without errors',
        () async {
      final db = await openInMemoryV2();
      addTearDown(db.close);

      final mineralImporter = MineralCatalogImporter(db);
      final rockImporter = RockCatalogImporter(db);
      final dao = CatalogDao(db);

      await mineralImporter.importFromJson(
        jsonEncode([
          {
            'name': 'Placeholderite',
            'material_type': 'mineral_species',
            'formula': null,
            'crystal_system': null,
            'ima_status': null,
            'is_example': true,
          },
        ]),
      );
      await rockImporter.importFromJson(
        jsonEncode([
          {
            'name': 'Breccia',
            'material_type': 'rock',
          },
        ]),
      );

      final m = await dao.getMaterialBySlug('placeholderite');
      expect(m, isNotNull);
      expect(m!.nameTr, isNull);
      expect(m.isExample, isTrue);
      expect(m.verificationStatus, CatalogVerificationStatus.unverified);

      final mDetail = await dao.getMineralDetail(m.id!);
      expect(mDetail, isNotNull);
      expect(mDetail!.formula, isNull);
      expect(mDetail.crystalSystem, isNull);

      final r = await dao.getMaterialBySlug('breccia');
      expect(r, isNotNull);
      final rDetail = await dao.getRockDetail(r!.id!);
      expect(rDetail, isNotNull);
      expect(rDetail!.rockOriginType, isNull);
    });

    test(
        '6 & 7. Search supports English, Turkish, alternative, and normalized names',
        () async {
      final db = await openInMemoryV2();
      addTearDown(db.close);

      final mineralImporter = MineralCatalogImporter(db);
      final dao = CatalogDao(db);

      await mineralImporter.importFromJson(
        jsonEncode([
          {
            'name': 'Sphalerite',
            'name_tr': 'Sfalerit',
            'material_type': 'mineral_species',
            'alternative_names': ['Çinko Blendi', 'Blende'],
          },
        ]),
      );

      final byEn = await dao.queryMaterials(query: 'Sphalerite');
      final byTr = await dao.queryMaterials(query: 'Sfalerit');
      final byAltFolded = await dao.queryMaterials(query: 'Cinko Blendi');
      final byAltExact = await dao.queryMaterials(query: 'Blende');

      expect(byEn.items.map((e) => e.name), ['Sphalerite']);
      expect(byTr.items.map((e) => e.name), ['Sphalerite']);
      expect(byAltFolded.items.map((e) => e.name), ['Sphalerite']);
      expect(byAltExact.items.map((e) => e.name), ['Sphalerite']);
    });

    test(
        '8. Re-importing the same JSON/CSV record is idempotent and transactional',
        () async {
      final db = await openInMemoryV2();
      addTearDown(db.close);

      final mineralImporter = MineralCatalogImporter(db);
      final dao = CatalogDao(db);

      const csvData =
          'name,name_tr,material_type,classification_slug,source_name,source_record_identifier,verification_status\n'
          'Barite,Barit,mineral_species,sulfates-chromates-molybdates-tungstates,IMA-CNMNC,IMA-1001,unverified\n';

      final first = await mineralImporter.importFromCsv(csvData);
      expect(first.inserted, 1);
      expect(first.updated, 0);

      final second = await mineralImporter.importFromCsv(csvData);
      expect(second.inserted, 0);
      expect(second.updated, 1);

      final page = await dao.queryMaterials(query: 'Barite');
      expect(page.totalCount, 1);

      // Failed batch rolls back cleanly without partial writes
      const brokenBatch = 'name,material_type,classification_slug\n'
          'ValidRow,mineral_species,silicates\n'
          'BrokenRow,mineral_species,non-existent-class-slug\n';
      await expectLater(
        () => mineralImporter.importFromCsv(brokenBatch),
        throwsA(isA<CatalogImportException>()),
      );
      expect((await dao.queryMaterials(query: 'ValidRow')).totalCount, 0);
    });

    test(
        '9. Invalid foreign keys, relationship types, and variety-as-synonym are rejected',
        () async {
      final dbWrapper = await openInMemoryV2();
      addTearDown(dbWrapper.close);

      final dao = CatalogDao(dbWrapper);
      final mineralImporter = MineralCatalogImporter(dbWrapper);

      await mineralImporter.importFromJson(
        jsonEncode([
          {'name': 'Quartz', 'material_type': 'mineral_species'},
          {'name': 'Citrine', 'material_type': 'mineral_variety'},
        ]),
      );

      final quartz = await dao.getMaterialBySlug('quartz');
      final citrine = await dao.getMaterialBySlug('citrine');

      // Invalid foreign key in relationship
      await expectLater(
        () => dao.addRelationship(
          MaterialRelationship(
            sourceMaterialId: quartz!.id!,
            targetMaterialId: 99999,
            relationshipType: RelationshipType.relatedTo,
            createdAt: DateTime.now().toUtc(),
          ),
        ),
        throwsA(isA<CatalogValidationException>()),
      );

      // Mineral variety cannot be linked as synonym_of
      await expectLater(
        () => dao.addRelationship(
          MaterialRelationship(
            sourceMaterialId: citrine!.id!,
            targetMaterialId: quartz!.id!,
            relationshipType: RelationshipType.synonymOf,
            createdAt: DateTime.now().toUtc(),
          ),
        ),
        throwsA(isA<CatalogValidationException>()),
      );

      // Invalid relationship_type rejected by SQLite CHECK constraint
      final rawDb = await dbWrapper.database;
      await expectLater(
        () => rawDb.insert('material_relationships', {
          'source_material_id': citrine!.id!,
          'target_material_id': quartz!.id!,
          'relationship_type': 'invalid_rel_type',
          'verification_status': 'unverified',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test(
        '10. Self-relationships, duplicate relationships, and hierarchy cycles are rejected',
        () async {
      final db = await openInMemoryV2();
      addTearDown(db.close);

      final dao = CatalogDao(db);
      final mineralImporter = MineralCatalogImporter(db);

      await mineralImporter.importFromJson(
        jsonEncode([
          {'name': 'NodeA', 'material_type': 'mineral_species'},
          {'name': 'NodeB', 'material_type': 'mineral_variety'},
          {'name': 'NodeC', 'material_type': 'mineral_variety'},
        ]),
      );

      final a = await dao.getMaterialBySlug('nodea');
      final b = await dao.getMaterialBySlug('nodeb');
      final c = await dao.getMaterialBySlug('nodec');
      final aId = a!.id!;
      final bId = b!.id!;
      final cId = c!.id!;
      final now = DateTime.now().toUtc();

      // Self relationship rejected
      await expectLater(
        () => dao.addRelationship(
          MaterialRelationship(
            sourceMaterialId: aId,
            targetMaterialId: aId,
            relationshipType: RelationshipType.relatedTo,
            createdAt: now,
          ),
        ),
        throwsA(isA<CatalogValidationException>()),
      );

      // B -> A, C -> B valid; A -> C would form a cycle!
      await dao.addRelationship(
        MaterialRelationship(
          sourceMaterialId: bId,
          targetMaterialId: aId,
          relationshipType: RelationshipType.varietyOf,
          createdAt: now,
        ),
      );
      await dao.addRelationship(
        MaterialRelationship(
          sourceMaterialId: cId,
          targetMaterialId: bId,
          relationshipType: RelationshipType.subtypeOf,
          createdAt: now,
        ),
      );

      // Duplicate relationship rejected
      await expectLater(
        () => dao.addRelationship(
          MaterialRelationship(
            sourceMaterialId: bId,
            targetMaterialId: aId,
            relationshipType: RelationshipType.varietyOf,
            createdAt: now,
          ),
        ),
        throwsA(isA<CatalogValidationException>()),
      );

      // Cycle A -> C rejected
      await expectLater(
        () => dao.addRelationship(
          MaterialRelationship(
            sourceMaterialId: aId,
            targetMaterialId: cId,
            relationshipType: RelationshipType.subtypeOf,
            createdAt: now,
          ),
        ),
        throwsA(isA<CatalogValidationException>()),
      );
    });

    test(
        '11. Offline catalog pagination queries and sync_history logging work cleanly',
        () async {
      final db = await openInMemoryV2();
      addTearDown(db.close);

      final jsonStr = await File('assets/minerals_db.json').readAsString();
      final local = LocalMineralDataSource(
        database: db,
        assetLoader: (_) async => jsonStr,
        seedVersion: 1,
      );
      final sync = MineralSyncService(
        localDataSource: local,
        remoteDataSource: _OfflineRemoteSource(),
      );
      final catalogSync = CatalogSyncService(
        database: db,
        mineralSyncService: sync,
      );
      final repo = MineralRepository(
        localDataSource: local,
        catalogSyncService: catalogSync,
      );

      final page1 = await repo.queryCatalogMaterials(limit: 20, offset: 0);
      final page2 = await repo.queryCatalogMaterials(limit: 20, offset: 20);

      expect(page1.items.length, 20);
      expect(page1.hasMore, isTrue);
      expect(page2.items.length, 20);
      expect(page1.totalCount, greaterThanOrEqualTo(62));

      // Offline sync records failure safely in sync_history without losing data
      final syncResult = await repo.syncWithRemote();
      expect(syncResult.status, SyncStatus.offline);

      final rawDb = await db.database;
      final history = await rawDb.query('sync_history');
      expect(history, isNotEmpty);
      expect(history.last['status'], 'offline');

      final after = await repo.queryCatalogMaterials(limit: 20, offset: 0);
      expect(after.totalCount, page1.totalCount);
    });
  });
}
