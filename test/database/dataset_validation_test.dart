import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mineralix/database/mineral_database.dart';
import 'package:mineralix/models/mineral.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
      'Curated assets/minerals_db.json satisfies quality and coverage criteria',
      () async {
    final jsonStr = await File('assets/minerals_db.json').readAsString();
    final db = MineralDatabase(
      dbPath: inMemoryDatabasePath,
      databaseFactory: databaseFactoryFfi,
    );
    addTearDown(db.close);

    final seedResult = await db.seedFromJsonString(jsonStr, seedVersion: 1);
    expect(seedResult.skippedInvalid, 0);

    final all = await db.queryMinerals();
    final verified = all
        .where((m) => m.verificationStatus == VerificationStatus.verified)
        .toList();
    final rocks = all.where((m) => m.isRock).toList();
    final minerals = all.where((m) => m.isMineral).toList();

    expect(verified.length, greaterThanOrEqualTo(50));
    expect(minerals.length, greaterThanOrEqualTo(20));
    expect(rocks.length, greaterThanOrEqualTo(10));

    final mineralNames = minerals.map((m) => m.name.toLowerCase()).toSet();
    final rockNames = rocks.map((r) => r.name.toLowerCase()).toSet();

    const requiredMinerals = [
      'quartz',
      'hematite',
      'magnetite',
      'calcite',
      'pyrite',
      'talc',
      'fluorite',
      'graphite',
      'feldspar',
      'mica',
      'gypsum',
      'halite',
      'olivine',
      'garnet',
      'apatite',
      'corundum',
      'topaz',
      'tourmaline',
      'malachite',
      'azurite',
    ];
    for (final name in requiredMinerals) {
      expect(mineralNames, contains(name), reason: 'Missing mineral: $name');
    }

    const requiredRocks = [
      'granite',
      'basalt',
      'limestone',
      'marble',
      'sandstone',
      'obsidian',
      'pumice',
      'slate',
      'gneiss',
      'quartzite',
    ];
    for (final name in requiredRocks) {
      expect(rockNames, contains(name), reason: 'Missing rock: $name');
    }

    for (final record in verified) {
      expect(record.sourceName, isNotNull,
          reason: '${record.name} missing sourceName');
      expect(record.sourceUrl, isNotNull,
          reason: '${record.name} missing sourceUrl');
      if (record.isRock) {
        expect(record.chemicalFormula, isNull,
            reason:
                'Rock ${record.name} should not have a single mineral formula');
      }
      if (record.imageUrl != null) {
        expect(record.hasVerifiedImage, isTrue);
      }
    }

    // Türkçe, uluslararası ve alternatif ad aramaları
    expect(
        (await db.queryMinerals(query: 'Kuvars'))
            .any((m) => m.name == 'Quartz'),
        isTrue);
    expect(
        (await db.queryMinerals(query: 'Süngertaşı'))
            .any((m) => m.name == 'Pumice'),
        isTrue);
    expect(
        (await db.queryMinerals(query: 'Kalker'))
            .any((m) => m.name == 'Limestone'),
        isTrue);
  });
}
