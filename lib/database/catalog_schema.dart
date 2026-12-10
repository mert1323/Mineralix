import 'package:sqflite/sqflite.dart';

/// DDL and initial classification/source skeleton for Mineralix catalog schema v2.
class CatalogSchema {
  const CatalogSchema._();

  static const int schemaVersion = 2;

  static Future<void> createCatalogTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS catalog_sources (
        id INTEGER PRIMARY KEY,
        source_name TEXT NOT NULL UNIQUE,
        source_url TEXT,
        publisher TEXT,
        publication_date TEXT,
        accessed_at TEXT NOT NULL,
        license_name TEXT,
        license_url TEXT,
        usage_permission_status TEXT NOT NULL DEFAULT 'reference_only'
          CHECK(usage_permission_status IN (
            'open_licensed',
            'permission_granted',
            'reference_only',
            'restricted_no_bulk_copy'
          )),
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS mineral_classifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        name_tr TEXT NOT NULL,
        slug TEXT NOT NULL UNIQUE,
        parent_id INTEGER REFERENCES mineral_classifications(id) ON DELETE RESTRICT,
        description TEXT,
        classification_system TEXT NOT NULL,
        source_id INTEGER REFERENCES catalog_sources(id) ON DELETE SET NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        CHECK(parent_id IS NULL OR parent_id != id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rock_classifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        name_tr TEXT NOT NULL,
        slug TEXT NOT NULL UNIQUE,
        parent_id INTEGER REFERENCES rock_classifications(id) ON DELETE RESTRICT,
        description TEXT,
        classification_system TEXT NOT NULL,
        version TEXT,
        source_id INTEGER REFERENCES catalog_sources(id) ON DELETE SET NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        CHECK(parent_id IS NULL OR parent_id != id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS geological_materials (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        slug TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        name_tr TEXT,
        normalized_name TEXT NOT NULL,
        normalized_name_tr TEXT,
        material_type TEXT NOT NULL
          CHECK(material_type IN (
            'mineral_species',
            'mineral_group',
            'mineral_variety',
            'mineral_series',
            'rock',
            'mineraloid',
            'meteorite'
          )),
        status TEXT NOT NULL DEFAULT 'active'
          CHECK(status IN ('active', 'inactive', 'deprecated', 'discredited')),
        verification_status TEXT NOT NULL DEFAULT 'unverified'
          CHECK(verification_status IN (
            'verified',
            'partially_verified',
            'unverified',
            'deprecated',
            'discredited'
          )),
        mineral_classification_id INTEGER REFERENCES mineral_classifications(id) ON DELETE SET NULL,
        rock_classification_id INTEGER REFERENCES rock_classifications(id) ON DELETE SET NULL,
        legacy_mineral_id INTEGER UNIQUE,
        is_example INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS mineral_details (
        material_id INTEGER PRIMARY KEY REFERENCES geological_materials(id) ON DELETE CASCADE,
        formula TEXT,
        crystal_system TEXT,
        ima_status TEXT,
        ima_reference TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS rock_details (
        material_id INTEGER PRIMARY KEY REFERENCES geological_materials(id) ON DELETE CASCADE,
        rock_origin_type TEXT,
        texture TEXT,
        mineral_composition_summary TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS material_names (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER NOT NULL REFERENCES geological_materials(id) ON DELETE CASCADE,
        language_code TEXT NOT NULL,
        name TEXT NOT NULL,
        normalized_name TEXT NOT NULL,
        name_type TEXT NOT NULL DEFAULT 'alternative'
          CHECK(name_type IN (
            'preferred',
            'synonym',
            'historical',
            'trade_name',
            'alternative'
          )),
        source_id INTEGER REFERENCES catalog_sources(id) ON DELETE SET NULL,
        verification_status TEXT NOT NULL DEFAULT 'unverified'
          CHECK(verification_status IN (
            'verified',
            'partially_verified',
            'unverified',
            'deprecated',
            'discredited'
          )),
        created_at TEXT NOT NULL,
        UNIQUE(material_id, language_code, normalized_name, name_type)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS material_relationships (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        source_material_id INTEGER NOT NULL REFERENCES geological_materials(id) ON DELETE CASCADE,
        target_material_id INTEGER NOT NULL REFERENCES geological_materials(id) ON DELETE CASCADE,
        relationship_type TEXT NOT NULL
          CHECK(relationship_type IN (
            'variety_of',
            'member_of_group',
            'member_of_series',
            'polymorph_of',
            'synonym_of',
            'subtype_of',
            'composed_of',
            'related_to'
          )),
        source_id INTEGER REFERENCES catalog_sources(id) ON DELETE SET NULL,
        verification_status TEXT NOT NULL DEFAULT 'unverified'
          CHECK(verification_status IN (
            'verified',
            'partially_verified',
            'unverified',
            'deprecated',
            'discredited'
          )),
        notes TEXT,
        created_at TEXT NOT NULL,
        CHECK(source_material_id != target_material_id),
        UNIQUE(source_material_id, target_material_id, relationship_type)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS material_source_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        material_id INTEGER NOT NULL REFERENCES geological_materials(id) ON DELETE CASCADE,
        source_id INTEGER NOT NULL REFERENCES catalog_sources(id) ON DELETE CASCADE,
        source_record_identifier TEXT,
        source_name_value TEXT,
        verification_status TEXT NOT NULL DEFAULT 'unverified'
          CHECK(verification_status IN (
            'verified',
            'partially_verified',
            'unverified',
            'deprecated',
            'discredited'
          )),
        verified_at TEXT,
        notes TEXT,
        UNIQUE(material_id, source_id, source_record_identifier)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS catalog_versions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        version_code TEXT NOT NULL UNIQUE,
        schema_version INTEGER NOT NULL,
        source_summary TEXT,
        record_count INTEGER NOT NULL DEFAULT 0,
        applied_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sync_type TEXT NOT NULL,
        status TEXT NOT NULL,
        added_count INTEGER NOT NULL DEFAULT 0,
        updated_count INTEGER NOT NULL DEFAULT 0,
        error_summary TEXT,
        started_at TEXT NOT NULL,
        finished_at TEXT
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_slug ON geological_materials(slug)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_norm_name ON geological_materials(normalized_name)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_norm_name_tr ON geological_materials(normalized_name_tr)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_type ON geological_materials(material_type)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_mineral_class ON geological_materials(mineral_classification_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_rock_class ON geological_materials(rock_classification_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_status ON geological_materials(status)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_gm_verification ON geological_materials(verification_status)',
    );

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mc_parent ON mineral_classifications(parent_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mc_slug ON mineral_classifications(slug)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_rc_parent ON rock_classifications(parent_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_rc_slug ON rock_classifications(slug)',
    );

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mn_material ON material_names(material_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mn_norm_name ON material_names(normalized_name)',
    );

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mr_source ON material_relationships(source_material_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mr_target ON material_relationships(target_material_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mr_type ON material_relationships(relationship_type)',
    );

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_msr_material ON material_source_records(material_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_msr_source ON material_source_records(source_id)',
    );
  }

  /// Seeds default reference sources and initial mineral/rock classification skeletons.
  static Future<void> seedInitialCatalogSkeleton(DatabaseExecutor db) async {
    final now = DateTime.now().toUtc().toIso8601String();

    final sources = [
      {
        'id': 1,
        'source_name': 'IMA-CNMNC',
        'source_url': 'https://cnmnc.units.it/',
        'publisher': 'International Mineralogical Association',
        'accessed_at': now,
        'usage_permission_status': 'reference_only',
        'notes':
            'Kabul edilmiş mineral türleri için birincil bilimsel referans.',
      },
      {
        'id': 2,
        'source_name': 'MTA',
        'source_url': 'https://www.mta.gov.tr/',
        'publisher': 'Maden Tetkik ve Arama Genel Müdürlüğü',
        'accessed_at': now,
        'usage_permission_status': 'restricted_no_bulk_copy',
        'notes':
            'Türkçe katalog adları ve yardımcı sınıflandırma referansı; izinsiz toplu kopyalama yapılmaz.',
      },
      {
        'id': 3,
        'source_name': 'USGS / Wikipedia',
        'source_url': 'https://www.usgs.gov/',
        'publisher': 'USGS / Wikimedia Foundation',
        'accessed_at': now,
        'usage_permission_status': 'reference_only',
        'notes': 'Başlangıç referans özeti.',
      },
      {
        'id': 4,
        'source_name': 'Seed / Başlangıç Verisi',
        'source_url': null,
        'publisher': 'Mineralix',
        'accessed_at': now,
        'usage_permission_status': 'reference_only',
        'notes': 'Uygulama başlangıç iskeleti veya örnek kayıt kaynağı.',
      },
    ];

    for (final src in sources) {
      await db.insert(
        'catalog_sources',
        src,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    const mineralClasses = [
      (1, 'Native Elements', 'Doğal Elementler', 'native-elements', 1),
      (
        2,
        'Sulfides and Sulfosalts',
        'Sülfürler ve Sülfotuzlar',
        'sulfides-and-sulfosalts',
        2
      ),
      (
        3,
        'Oxides and Hydroxides',
        'Oksitler ve Hidroksitler',
        'oxides-and-hydroxides',
        3
      ),
      (4, 'Halides', 'Halojenürler', 'halides', 4),
      (
        5,
        'Carbonates and Nitrates',
        'Karbonatlar ve Nitratlar',
        'carbonates-and-nitrates',
        5
      ),
      (6, 'Borates', 'Boratlar', 'borates', 6),
      (
        7,
        'Sulfates, Chromates, Molybdates and Tungstates',
        'Sülfatlar, Kromatlar, Molibdatlar ve Tungstatlar',
        'sulfates-chromates-molybdates-tungstates',
        7,
      ),
      (
        8,
        'Phosphates, Arsenates and Vanadates',
        'Fosfatlar, Arsenatlar ve Vanadatlar',
        'phosphates-arsenates-vanadates',
        8,
      ),
      (9, 'Silicates', 'Silikatlar', 'silicates', 9),
      (10, 'Organic Minerals', 'Organik Mineraller', 'organic-minerals', 10),
    ];

    for (final mc in mineralClasses) {
      await db.insert(
        'mineral_classifications',
        {
          'id': mc.$1,
          'name': mc.$2,
          'name_tr': mc.$3,
          'slug': mc.$4,
          'parent_id': null,
          'description': null,
          'classification_system': 'Mineralix Başlangıç Mineral İskeleti',
          'source_id': 1,
          'sort_order': mc.$5,
          'is_active': 1,
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    const rockRootClasses = [
      (1, 'Igneous Rocks', 'Magmatik Kayaçlar', 'igneous-rocks', 1),
      (2, 'Sedimentary Rocks', 'Tortul Kayaçlar', 'sedimentary-rocks', 2),
      (3, 'Metamorphic Rocks', 'Metamorfik Kayaçlar', 'metamorphic-rocks', 3),
    ];

    for (final rc in rockRootClasses) {
      await db.insert(
        'rock_classifications',
        {
          'id': rc.$1,
          'name': rc.$2,
          'name_tr': rc.$3,
          'slug': rc.$4,
          'parent_id': null,
          'description': null,
          'classification_system': 'Mineralix Başlangıç Kayaç İskeleti',
          'version': '1.0-skeleton',
          'source_id': 3,
          'sort_order': rc.$5,
          'is_active': 1,
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    const rockSubClasses = [
      (
        4,
        'Plutonic Igneous Rocks',
        'Plütonik Kayaçlar',
        'plutonic-igneous-rocks',
        1,
        1
      ),
      (
        5,
        'Volcanic Igneous Rocks',
        'Volkanik Kayaçlar',
        'volcanic-igneous-rocks',
        1,
        2
      ),
      (
        6,
        'Clastic Sedimentary Rocks',
        'Kırıntılı Tortul Kayaçlar',
        'clastic-sedimentary-rocks',
        2,
        1
      ),
      (
        7,
        'Chemical Sedimentary Rocks',
        'Kimyasal Tortul Kayaçlar',
        'chemical-sedimentary-rocks',
        2,
        2
      ),
      (
        8,
        'Organic Sedimentary Rocks',
        'Organik Tortul Kayaçlar',
        'organic-sedimentary-rocks',
        2,
        3
      ),
      (
        9,
        'Regional Metamorphic Rocks',
        'Bölgesel Metamorfik Kayaçlar',
        'regional-metamorphic-rocks',
        3,
        1
      ),
      (
        10,
        'Contact Metamorphic Rocks',
        'Kontakt Metamorfik Kayaçlar',
        'contact-metamorphic-rocks',
        3,
        2
      ),
    ];

    for (final rsc in rockSubClasses) {
      await db.insert(
        'rock_classifications',
        {
          'id': rsc.$1,
          'name': rsc.$2,
          'name_tr': rsc.$3,
          'slug': rsc.$4,
          'parent_id': rsc.$5,
          'description': null,
          'classification_system': 'Mineralix Başlangıç Kayaç İskeleti',
          'version': '1.0-skeleton',
          'source_id': 3,
          'sort_order': rsc.$6,
          'is_active': 1,
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }
}
