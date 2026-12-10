import 'dart:convert';
import '../../database/mineral_database.dart';
import '../../utils/csv_table_parser.dart';
import 'catalog_data_validator.dart';
import 'classification_importer.dart';
import 'duplicate_detector.dart';
import 'mineral_catalog_importer.dart';

/// Idempotent, transactional importer for rocks and rock classification links.
class RockCatalogImporter {
  final MineralDatabase _database;
  final CatalogDataValidator _validator;
  final DuplicateDetector _duplicateDetector;

  RockCatalogImporter(
    this._database, {
    CatalogDataValidator? validator,
    DuplicateDetector? duplicateDetector,
  })  : _validator = validator ?? const CatalogDataValidator(),
        _duplicateDetector = duplicateDetector ?? const DuplicateDetector();

  Future<CatalogImportSummary> importFromJson(String jsonStr) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonStr);
    } on FormatException catch (e) {
      throw CatalogImportException('Bozuk kayaç JSON verisi: ${e.message}');
    }
    if (decoded is! List) {
      throw const CatalogImportException('Kayaç JSON verisi liste olmalıdır.');
    }
    final rows = decoded
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    return MaterialCatalogImportSupport.importMaps(
      database: _database,
      validator: _validator,
      duplicateDetector: _duplicateDetector,
      rawRows: rows,
      expectRock: true,
    );
  }

  Future<CatalogImportSummary> importFromCsv(String csvStr) async {
    final rows = CsvTableParser.parseToMaps(csvStr)
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    return MaterialCatalogImportSupport.importMaps(
      database: _database,
      validator: _validator,
      duplicateDetector: _duplicateDetector,
      rawRows: rows,
      expectRock: true,
    );
  }
}
