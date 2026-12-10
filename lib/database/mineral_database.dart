import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/mineral.dart';
import 'catalog_migration.dart';
import 'catalog_schema.dart';

class MineralDatabaseException implements Exception {
  final String message;
  final Object? cause;

  const MineralDatabaseException(this.message, [this.cause]);

  @override
  String toString() => message;
}

/// Manages the local SQLite database for minerals and rocks.
class MineralDatabase {
  static const int schemaVersion = CatalogSchema.schemaVersion;
  static const String defaultDbName = 'mineralix.db';
  static const String tableMinerals = 'minerals';
  static const String tableMetadata = 'db_metadata';

  final String? _customPath;
  final DatabaseFactory? _databaseFactory;
  Database? _db;
  Future<Database>? _opening;

  MineralDatabase({
    String? dbPath,
    DatabaseFactory? databaseFactory,
  })  : _customPath = dbPath,
        _databaseFactory = databaseFactory;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    if (_opening != null) return _opening!;
    _opening = _openDatabase();
    try {
      _db = await _opening!;
      return _db!;
    } finally {
      _opening = null;
    }
  }

  Future<Database> _openDatabase() async {
    if (kIsWeb && _databaseFactory == null) {
      throw const MineralDatabaseException(
        'Yerel SQLite veri tabanı web platformunda desteklenmiyor.',
      );
    }

    try {
      final factory = _databaseFactory ?? databaseFactory;
      final path =
          _customPath ?? p.join(await getDatabasesPath(), defaultDbName);

      return await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: schemaVersion,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );
    } catch (e) {
      throw MineralDatabaseException(
        'Yerel veri tabanı açılamadı.',
        e,
      );
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableMinerals (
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
      'CREATE INDEX idx_minerals_material_type ON $tableMinerals(material_type)',
    );
    await db.execute(
      'CREATE INDEX idx_minerals_category ON $tableMinerals(category)',
    );
    await db.execute(
      'CREATE INDEX idx_minerals_name ON $tableMinerals(name)',
    );
    await db.execute(
      'CREATE INDEX idx_minerals_verification ON $tableMinerals(verification_status)',
    );

    await db.execute('''
      CREATE TABLE $tableMetadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await CatalogSchema.createCatalogTables(db);
    await CatalogSchema.seedInitialCatalogSkeleton(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await CatalogSchema.createCatalogTables(db);
      await CatalogSchema.seedInitialCatalogSkeleton(db);
      await CatalogMigration.migrateV1MineralsToV2(db);
    }
  }

  Future<String?> getMetadata(String key) async {
    final db = await database;
    final rows = await db.query(
      tableMetadata,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setMetadata(String key, String value) async {
    final db = await database;
    await db.insert(
      tableMetadata,
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int> count() async {
    final db = await database;
    final result =
        await db.rawQuery('SELECT COUNT(*) AS cnt FROM $tableMinerals');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Seeds initial records from a JSON list string only when the seed version
  /// has not been applied yet or the database is empty.
  Future<SeedResult> seedFromJsonString(
    String jsonStr, {
    required int seedVersion,
  }) async {
    final currentSeedVersion = int.tryParse(
      (await getMetadata('seed_version')) ?? '',
    );
    final existingCount = await count();

    if (currentSeedVersion == seedVersion && existingCount > 0) {
      return const SeedResult(
        inserted: 0,
        updated: 0,
        skippedInvalid: 0,
        alreadySeeded: true,
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(jsonStr);
    } on FormatException catch (e) {
      throw MineralDatabaseException('Başlangıç JSON dosyası bozuk.', e);
    }

    if (decoded is! List) {
      throw const MineralDatabaseException(
        'Başlangıç JSON verisi liste formatında değil.',
      );
    }

    final parsed = <Mineral>[];
    int skippedInvalid = 0;
    for (final item in decoded) {
      final mineral = Mineral.tryFromJson(item);
      if (mineral == null) {
        skippedInvalid++;
      } else {
        parsed.add(mineral);
      }
    }

    final upsertResult = await upsertMinerals(
      parsed,
      isSeedData: true,
    );

    await setMetadata('seed_version', seedVersion.toString());

    return SeedResult(
      inserted: upsertResult.inserted,
      updated: upsertResult.updated,
      skippedInvalid: skippedInvalid,
      alreadySeeded: false,
    );
  }

  /// Inserts or updates records safely without creating duplicate names/types
  /// and without deleting existing local custom records.
  Future<UpsertResult> upsertMinerals(
    List<Mineral> records, {
    bool isSeedData = false,
  }) async {
    if (records.isEmpty) {
      return const UpsertResult(inserted: 0, updated: 0);
    }

    final db = await database;
    int inserted = 0;
    int updated = 0;

    final deduped = _deduplicateList(records);

    await db.transaction((txn) async {
      final existingRows = await txn.query(
        tableMinerals,
        columns: [
          'id',
          'name',
          'material_type',
          'updated_at',
          'is_local_custom'
        ],
      );

      final existingById = <int, Map<String, Object?>>{};
      final existingIdByKey = <String, int>{};

      for (final row in existingRows) {
        final id = row['id'] as int;
        final name = (row['name'] as String).trim().toLowerCase();
        final type = row['material_type'] as String;
        existingById[id] = row;
        existingIdByKey['$type::$name'] = id;
      }

      for (final record in deduped) {
        final dedupKey =
            '${record.materialType.jsonValue}::${record.name.trim().toLowerCase()}';
        final targetId = existingById.containsKey(record.id)
            ? record.id
            : existingIdByKey[dedupKey];

        if (targetId == null) {
          await txn.insert(
            tableMinerals,
            _toDbMap(record, isLocalCustom: !isSeedData),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
          await CatalogMigration.syncMineralModelToCatalog(txn, record);
          existingById[record.id] = {
            'id': record.id,
            'name': record.name,
            'material_type': record.materialType.jsonValue,
            'updated_at': record.updatedAt?.toIso8601String(),
            'is_local_custom': isSeedData ? 0 : 1,
          };
          existingIdByKey[dedupKey] = record.id;
          inserted++;
          continue;
        }

        final existing = existingById[targetId]!;
        final existingIsCustom =
            (existing['is_local_custom'] as int? ?? 0) == 1;
        if (isSeedData && existingIsCustom) {
          continue;
        }

        final existingUpdatedAt = DateTime.tryParse(
          existing['updated_at'] as String? ?? '',
        );
        if (existingUpdatedAt != null &&
            record.updatedAt != null &&
            record.updatedAt!.isBefore(existingUpdatedAt)) {
          continue;
        }

        final adjusted =
            targetId == record.id ? record : record.copyWith(id: targetId);
        await txn.update(
          tableMinerals,
          _toDbMap(adjusted, isLocalCustom: existingIsCustom || !isSeedData),
          where: 'id = ?',
          whereArgs: [targetId],
        );
        await CatalogMigration.syncMineralModelToCatalog(txn, adjusted);
        updated++;
      }
    });

    return UpsertResult(inserted: inserted, updated: updated);
  }

  Future<List<Mineral>> queryMinerals({
    String? query,
    MaterialType? materialType,
    String? category,
    VerificationStatus? verificationStatus,
  }) async {
    final db = await database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (materialType != null) {
      whereClauses.add('material_type = ?');
      whereArgs.add(materialType.jsonValue);
    }

    if (category != null && category.trim().isNotEmpty) {
      whereClauses.add('category = ?');
      whereArgs.add(category.trim());
    }

    if (verificationStatus != null) {
      whereClauses.add('verification_status = ?');
      whereArgs.add(verificationStatus.jsonValue);
    }

    if (query != null && query.trim().isNotEmpty) {
      final normalized = _normalizeSearchText(query);
      whereClauses.add('search_index LIKE ?');
      whereArgs.add('%$normalized%');
    }

    final rows = await db.query(
      tableMinerals,
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'COALESCE(name_tr, name) COLLATE NOCASE ASC',
    );

    return rows.map(_fromDbMap).toList();
  }

  Future<Mineral?> getById(int id) async {
    final db = await database;
    final rows = await db.query(
      tableMinerals,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _fromDbMap(rows.first);
  }

  Future<List<String>> getCategories({MaterialType? materialType}) async {
    final db = await database;
    final where = <String>['category IS NOT NULL', "TRIM(category) != ''"];
    final args = <Object?>[];

    if (materialType != null) {
      where.add('material_type = ?');
      args.add(materialType.jsonValue);
    }

    final rows = await db.query(
      tableMinerals,
      distinct: true,
      columns: ['category'],
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'category COLLATE NOCASE ASC',
    );

    return rows
        .map((r) => r['category'] as String?)
        .whereType<String>()
        .toList();
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  List<Mineral> _deduplicateList(List<Mineral> records) {
    final byKey = <String, Mineral>{};
    for (final record in records) {
      final key =
          '${record.materialType.jsonValue}::${record.name.trim().toLowerCase()}';
      final existing = byKey[key];
      if (existing == null ||
          record.verificationStatus.index < existing.verificationStatus.index) {
        byKey[key] = record;
      }
    }
    return byKey.values.toList();
  }

  Map<String, Object?> _toDbMap(
    Mineral mineral, {
    required bool isLocalCustom,
  }) {
    return {
      'id': mineral.id,
      'name': mineral.name,
      'name_tr': mineral.nameTr,
      'alternative_names': jsonEncode(mineral.alternativeNames),
      'search_index': _buildSearchIndex(mineral),
      'material_type': mineral.materialType.jsonValue,
      'category': mineral.category,
      'chemical_formula': mineral.chemicalFormula,
      'chemical_composition': mineral.chemicalComposition,
      'hardness_min': mineral.hardnessMin,
      'hardness_max': mineral.hardnessMax,
      'luster': mineral.luster,
      'colors': jsonEncode(mineral.colors),
      'streak': mineral.streak,
      'magnetic_behavior': mineral.magneticBehavior.jsonValue,
      'cleavage': mineral.cleavage,
      'fracture': mineral.fracture,
      'specific_gravity_min': mineral.specificGravityMin,
      'specific_gravity_max': mineral.specificGravityMax,
      'crystal_system': mineral.crystalSystem,
      'transparency': mineral.transparency,
      'tenacity': mineral.tenacity,
      'description': mineral.description,
      'description_tr': mineral.descriptionTr,
      'formation': mineral.formation,
      'common_uses': jsonEncode(mineral.commonUses),
      'identification_notes': mineral.identificationNotes,
      'image_url': mineral.imageUrl,
      'additional_images': jsonEncode(mineral.additionalImages),
      'image_source': mineral.imageSource,
      'image_license': mineral.imageLicense,
      'source_name': mineral.sourceName,
      'source_url': mineral.sourceUrl,
      'source_reference': mineral.sourceReference,
      'verification_status': mineral.verificationStatus.jsonValue,
      'last_verified_at': mineral.lastVerifiedAt?.toIso8601String(),
      'updated_at': mineral.updatedAt?.toIso8601String(),
      'mta_slug': mineral.mtaSlug,
      'mindat_id': mineral.mindatId,
      'is_local_custom': isLocalCustom ? 1 : 0,
    };
  }

  Mineral _fromDbMap(Map<String, Object?> map) {
    return Mineral(
      id: map['id'] as int,
      name: map['name'] as String,
      nameTr: map['name_tr'] as String?,
      alternativeNames: _decodeStringList(map['alternative_names']),
      materialType: MaterialType.fromJson(map['material_type']),
      category: map['category'] as String?,
      chemicalFormula: map['chemical_formula'] as String?,
      chemicalComposition: map['chemical_composition'] as String?,
      hardnessMin: (map['hardness_min'] as num?)?.toDouble(),
      hardnessMax: (map['hardness_max'] as num?)?.toDouble(),
      luster: map['luster'] as String?,
      colors: _decodeStringList(map['colors']),
      streak: map['streak'] as String?,
      magneticBehavior: MagneticBehavior.fromJson(map['magnetic_behavior']),
      cleavage: map['cleavage'] as String?,
      fracture: map['fracture'] as String?,
      specificGravityMin: (map['specific_gravity_min'] as num?)?.toDouble(),
      specificGravityMax: (map['specific_gravity_max'] as num?)?.toDouble(),
      crystalSystem: map['crystal_system'] as String?,
      transparency: map['transparency'] as String?,
      tenacity: map['tenacity'] as String?,
      description: map['description'] as String?,
      descriptionTr: map['description_tr'] as String?,
      formation: map['formation'] as String?,
      commonUses: _decodeStringList(map['common_uses']),
      identificationNotes: map['identification_notes'] as String?,
      imageUrl: map['image_url'] as String?,
      additionalImages: _decodeStringList(map['additional_images']),
      imageSource: map['image_source'] as String?,
      imageLicense: map['image_license'] as String?,
      sourceName: map['source_name'] as String?,
      sourceUrl: map['source_url'] as String?,
      sourceReference: map['source_reference'] as String?,
      verificationStatus:
          VerificationStatus.fromJson(map['verification_status']),
      lastVerifiedAt: DateTime.tryParse(
        map['last_verified_at'] as String? ?? '',
      ),
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
      mtaSlug: map['mta_slug'] as String?,
      mindatId: map['mindat_id'] as int?,
    );
  }

  List<String> _decodeStringList(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {
      // Bozuk liste verisi uygulamayı çökertmemeli.
    }
    return const [];
  }

  String _buildSearchIndex(Mineral mineral) {
    final parts = <String>[
      mineral.name,
      if (mineral.nameTr != null) mineral.nameTr!,
      ...mineral.alternativeNames,
      if (mineral.chemicalFormula != null) mineral.chemicalFormula!,
      if (mineral.category != null) mineral.category!,
      if (mineral.mtaSlug != null) mineral.mtaSlug!,
    ];
    return _normalizeSearchText(parts.join(' '));
  }

  static String _normalizeSearchText(String text) {
    return text.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().trim();
  }
}

class SeedResult {
  final int inserted;
  final int updated;
  final int skippedInvalid;
  final bool alreadySeeded;

  const SeedResult({
    required this.inserted,
    required this.updated,
    required this.skippedInvalid,
    required this.alreadySeeded,
  });
}

class UpsertResult {
  final int inserted;
  final int updated;

  const UpsertResult({
    required this.inserted,
    required this.updated,
  });
}
