import '../../models/catalog_material.dart';
import '../../models/classification_node.dart';
import '../../utils/catalog_text_normalizer.dart';

class CatalogImportRecord {
  final String name;
  final String? nameTr;
  final String slug;
  final GeologicalMaterialType materialType;
  final CatalogVerificationStatus verificationStatus;
  final MaterialStatus status;
  final String? classificationSlug;
  final String? formula;
  final String? crystalSystem;
  final String? imaStatus;
  final String? imaReference;
  final String? rockOriginType;
  final String? texture;
  final String? mineralCompositionSummary;
  final List<String> alternativeNames;
  final String? sourceName;
  final String? sourceRecordIdentifier;
  final bool isExample;

  const CatalogImportRecord({
    required this.name,
    this.nameTr,
    required this.slug,
    required this.materialType,
    this.verificationStatus = CatalogVerificationStatus.unverified,
    this.status = MaterialStatus.active,
    this.classificationSlug,
    this.formula,
    this.crystalSystem,
    this.imaStatus,
    this.imaReference,
    this.rockOriginType,
    this.texture,
    this.mineralCompositionSummary,
    this.alternativeNames = const [],
    this.sourceName,
    this.sourceRecordIdentifier,
    this.isExample = false,
  });
}

class ValidationOutcome<T> {
  final T? value;
  final List<String> errors;

  const ValidationOutcome({this.value, this.errors = const []});

  bool get isValid => value != null && errors.isEmpty;
}

/// Validates incoming catalog records, classifications, and relationships
/// before database writes occur.
class CatalogDataValidator {
  const CatalogDataValidator();

  ValidationOutcome<CatalogImportRecord> validateMaterialMap(
    Map<String, dynamic> raw, {
    required bool expectRock,
  }) {
    final errors = <String>[];

    final rawName = raw['name']?.toString().trim() ?? '';
    if (rawName.isEmpty) {
      errors.add('Materyal adı (name) zorunludur.');
    }

    final rawType = raw['material_type'] ?? raw['materialType'];
    final GeologicalMaterialType? parsedType = rawType == null
        ? (expectRock
            ? GeologicalMaterialType.rock
            : GeologicalMaterialType.mineralSpecies)
        : GeologicalMaterialType.tryParse(rawType.toString());

    if (parsedType == null) {
      errors.add('Geçersiz material_type değeri: $rawType');
    } else if (expectRock && !parsedType.isRock) {
      errors.add(
        'RockCatalogImporter yalnızca kayaç (rock) kayıtlarını kabul eder: $rawType',
      );
    } else if (!expectRock && parsedType.isRock) {
      errors.add(
        'MineralCatalogImporter kayaç (rock) kayıtlarını kabul etmez.',
      );
    }

    final rawStatus = raw['verification_status'] ?? raw['verificationStatus'];
    final CatalogVerificationStatus verificationStatus;
    if (rawStatus == null || rawStatus.toString().trim().isEmpty) {
      verificationStatus = CatalogVerificationStatus.unverified;
    } else {
      final parsedStatus =
          CatalogVerificationStatus.tryParse(rawStatus.toString());
      if (parsedStatus == null) {
        errors.add('Geçersiz verification_status değeri: $rawStatus');
        verificationStatus = CatalogVerificationStatus.unverified;
      } else {
        verificationStatus = parsedStatus;
      }
    }

    final rawMaterialStatus = raw['status'];
    final MaterialStatus materialStatus;
    if (rawMaterialStatus == null ||
        rawMaterialStatus.toString().trim().isEmpty) {
      materialStatus = MaterialStatus.active;
    } else {
      final parsedMStatus =
          MaterialStatus.tryParse(rawMaterialStatus.toString());
      if (parsedMStatus == null) {
        errors.add('Geçersiz status değeri: $rawMaterialStatus');
        materialStatus = MaterialStatus.active;
      } else {
        materialStatus = parsedMStatus;
      }
    }

    final rawSlug = raw['slug']?.toString().trim();
    final resolvedSlug = (rawSlug != null && rawSlug.isNotEmpty)
        ? CatalogTextNormalizer.toSlug(rawSlug)
        : CatalogTextNormalizer.toSlug(rawName);
    if (resolvedSlug.isEmpty) {
      errors.add('Geçerli bir slug oluşturulamadı.');
    }

    final isExample = _parseBool(raw['is_example'] ?? raw['isExample']);
    final effectiveVerification =
        (isExample && verificationStatus == CatalogVerificationStatus.verified)
            ? CatalogVerificationStatus.unverified
            : verificationStatus;

    if (errors.isNotEmpty || parsedType == null) {
      return ValidationOutcome(errors: errors);
    }

    final altRaw = raw['alternative_names'] ?? raw['alternativeNames'];
    final altList = _parseAltNames(altRaw);

    return ValidationOutcome(
      value: CatalogImportRecord(
        name: rawName,
        nameTr: _nullableString(raw['name_tr'] ?? raw['nameTr']),
        slug: resolvedSlug,
        materialType: parsedType,
        verificationStatus: effectiveVerification,
        status: materialStatus,
        classificationSlug: _nullableString(
          raw['classification_slug'] ?? raw['classificationSlug'],
        ),
        formula: _nullableString(raw['formula'] ?? raw['chemical_formula']),
        crystalSystem: _nullableString(
          raw['crystal_system'] ?? raw['crystalSystem'],
        ),
        imaStatus: _nullableString(raw['ima_status'] ?? raw['imaStatus']),
        imaReference:
            _nullableString(raw['ima_reference'] ?? raw['imaReference']),
        rockOriginType: _nullableString(
          raw['rock_origin_type'] ?? raw['rockOriginType'],
        ),
        texture: _nullableString(raw['texture']),
        mineralCompositionSummary: _nullableString(
          raw['mineral_composition_summary'] ??
              raw['mineralCompositionSummary'],
        ),
        alternativeNames: altList,
        sourceName: _nullableString(raw['source_name'] ?? raw['sourceName']),
        sourceRecordIdentifier: _nullableString(
          raw['source_record_identifier'] ?? raw['sourceRecordIdentifier'],
        ),
        isExample: isExample,
      ),
    );
  }

  ValidationOutcome<ClassificationNode> validateClassificationMap(
    Map<String, dynamic> raw, {
    required ClassificationDomain domain,
  }) {
    final errors = <String>[];
    final name = raw['name']?.toString().trim() ?? '';
    final nameTr = (raw['name_tr'] ?? raw['nameTr'])?.toString().trim() ?? '';
    if (name.isEmpty) errors.add('Sınıf İngilizce adı (name) zorunludur.');
    if (nameTr.isEmpty) errors.add('Sınıf Türkçe adı (name_tr) zorunludur.');

    final rawSlug = raw['slug']?.toString().trim();
    final slug = (rawSlug != null && rawSlug.isNotEmpty)
        ? CatalogTextNormalizer.toSlug(rawSlug)
        : CatalogTextNormalizer.toSlug(name);
    if (slug.isEmpty) errors.add('Geçerli slug oluşturulamadı.');

    final parentSlug = _nullableString(raw['parent_slug'] ?? raw['parentSlug']);
    if (parentSlug != null &&
        CatalogTextNormalizer.toSlug(parentSlug) == slug) {
      errors.add('Bir sınıflandırma kendi alt sınıfı olamaz ($slug).');
    }

    if (errors.isNotEmpty) {
      return ValidationOutcome(errors: errors);
    }

    final now = DateTime.now().toUtc();
    return ValidationOutcome(
      value: ClassificationNode(
        domain: domain,
        name: name,
        nameTr: nameTr,
        slug: slug,
        description: _nullableString(raw['description']),
        classificationSystem: _nullableString(
                raw['classification_system'] ?? raw['classificationSystem']) ??
            'Özel İçe Aktarılan Sınıflandırma',
        version: _nullableString(raw['version']),
        sortOrder: int.tryParse(
                (raw['sort_order'] ?? raw['sortOrder'] ?? '0').toString()) ??
            0,
        isActive: !_isFalse(raw['is_active'] ?? raw['isActive']),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  static String? _nullableString(Object? value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static bool _parseBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value == 1;
    if (value is String) {
      final norm = value.trim().toLowerCase();
      return norm == 'true' || norm == '1' || norm == 'yes' || norm == 'evet';
    }
    return false;
  }

  static bool _isFalse(Object? value) {
    if (value is bool) return !value;
    if (value is num) return value == 0;
    if (value is String) {
      final norm = value.trim().toLowerCase();
      return norm == 'false' || norm == '0' || norm == 'no';
    }
    return false;
  }

  static List<String> _parseAltNames(Object? raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return raw
          .split(RegExp(r'[;|,]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }
}
