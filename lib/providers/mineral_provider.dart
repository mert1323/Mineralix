import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../database/mineral_database.dart';
import '../models/catalog_material.dart';
import '../models/classification_node.dart';
import '../models/mineral.dart';
import '../repositories/mineral_repository.dart';
import '../services/local_mineral_data_source.dart';
import '../services/mineral_sync_service.dart';

class MineralProvider extends ChangeNotifier {
  final MineralRepository _repository;

  List<Mineral> _allRecords = [];
  List<Mineral> _filteredRecords = [];
  List<String> _categories = [];
  List<ClassificationNode> _mineralClassifications = [];
  List<ClassificationNode> _rockClassifications = [];
  String _searchQuery = '';
  MaterialType? _selectedMaterialType;
  String? _selectedCategory;
  bool _verifiedOnly = false;
  Mineral? _selectedMineral;
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _error;
  String? _syncMessage;
  SyncStatus? _lastSyncStatus;

  MineralProvider({
    MineralRepository? repository,
    bool autoInit = true,
  }) : _repository = repository ?? MineralRepository() {
    if (autoInit) {
      initData();
    }
  }

  Future<void> initData() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _allRecords = await _repository.getAllMinerals();
      _categories = await _repository.getCategories(
        materialType: _selectedMaterialType,
      );
      _mineralClassifications = await _repository.getMineralClassifications();
      _rockClassifications = await _repository.getRockClassifications();
      _applyLocalFilters();
    } on MineralDatabaseException catch (e) {
      _error = e.message;
      await _loadAssetFallback();
    } catch (_) {
      _error = 'Mineral ve kayaç kayıtları yüklenemedi.';
      await _loadAssetFallback();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadAssetFallback() async {
    try {
      final jsonStr = await rootBundle.loadString(
        LocalMineralDataSource.defaultAssetPath,
      );
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        _allRecords =
            decoded.map(Mineral.tryFromJson).whereType<Mineral>().toList();
      }
    } catch (_) {
      _allRecords = List<Mineral>.from(_emergencyFallbackRecords);
    }
    if (_allRecords.isEmpty) {
      _allRecords = List<Mineral>.from(_emergencyFallbackRecords);
    }
    _rebuildCategoriesFromMemory();
    _applyLocalFilters();
  }

  /// Offline-safe incremental sync with remote catalog.
  Future<SyncResult> syncWithRemote() async {
    if (_isSyncing) {
      return const SyncResult(
        status: SyncStatus.upToDate,
        message: 'Senkronizasyon zaten devam ediyor.',
      );
    }

    _isSyncing = true;
    _syncMessage = null;
    notifyListeners();

    try {
      final result = await _repository.syncWithRemote();
      _lastSyncStatus = result.status;
      _syncMessage = result.message;

      if (result.addedCount > 0 || result.updatedCount > 0) {
        _allRecords = await _repository.getAllMinerals();
        _categories = await _repository.getCategories(
          materialType: _selectedMaterialType,
        );
        _mineralClassifications = await _repository.getMineralClassifications();
        _rockClassifications = await _repository.getRockClassifications();
        _applyLocalFilters();
      }
      return result;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  List<Mineral> get minerals => List.unmodifiable(_filteredRecords);
  List<Mineral> get allRecords => List.unmodifiable(_allRecords);
  List<ClassificationNode> get mineralClassifications =>
      List.unmodifiable(_mineralClassifications);
  List<ClassificationNode> get rockClassifications =>
      List.unmodifiable(_rockClassifications);
  List<ClassificationNode> get mineralRootClassifications => List.unmodifiable(
      _mineralClassifications.where((c) => c.parentId == null));
  List<ClassificationNode> get rockRootClassifications =>
      List.unmodifiable(_rockClassifications.where((c) => c.parentId == null));

  List<ClassificationNode> subClassificationsFor(ClassificationNode parent) {
    final source = parent.domain == ClassificationDomain.mineral
        ? _mineralClassifications
        : _rockClassifications;
    return source.where((c) => c.parentId == parent.id).toList();
  }

  Future<CatalogPageResult<GeologicalMaterial>> queryCatalogPage({
    String? query,
    GeologicalMaterialType? materialType,
    int? mineralClassificationId,
    int? rockClassificationId,
    CatalogVerificationStatus? verificationStatus,
    int limit = 50,
    int offset = 0,
  }) {
    return _repository.queryCatalogMaterials(
      query: query,
      materialType: materialType,
      mineralClassificationId: mineralClassificationId,
      rockClassificationId: rockClassificationId,
      verificationStatus: verificationStatus,
      limit: limit,
      offset: offset,
    );
  }

  String get searchQuery => _searchQuery;
  MaterialType? get selectedMaterialType => _selectedMaterialType;
  String? get selectedCategory => _selectedCategory;
  bool get verifiedOnly => _verifiedOnly;
  List<String> get categories => List.unmodifiable(_categories);
  Mineral? get selectedMineral => _selectedMineral;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get error => _error;
  String? get syncMessage => _syncMessage;
  SyncStatus? get lastSyncStatus => _lastSyncStatus;

  static List<Mineral> get sampleMinerals => _emergencyFallbackRecords;

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _applyLocalFilters();
    notifyListeners();
  }

  void setMaterialType(MaterialType? type) {
    if (_selectedMaterialType == type) return;
    _selectedMaterialType = type;
    _selectedCategory = null;
    _rebuildCategoriesFromMemory();
    _applyLocalFilters();
    notifyListeners();
  }

  void setCategory(String? category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    _applyLocalFilters();
    notifyListeners();
  }

  void setVerifiedOnly(bool value) {
    if (_verifiedOnly == value) return;
    _verifiedOnly = value;
    _applyLocalFilters();
    notifyListeners();
  }

  void clearSyncMessage() {
    _syncMessage = null;
    notifyListeners();
  }

  void selectMineral(Mineral mineral) {
    _selectedMineral = mineral;
    notifyListeners();
  }

  void clearSelection() {
    _selectedMineral = null;
    notifyListeners();
  }

  Mineral? findById(int id) {
    for (final m in _allRecords) {
      if (m.id == id) return m;
    }
    return null;
  }

  void _rebuildCategoriesFromMemory() {
    final cats = <String>{};
    for (final m in _allRecords) {
      if (_selectedMaterialType != null &&
          m.materialType != _selectedMaterialType) {
        continue;
      }
      final cat = m.category?.trim();
      if (cat != null && cat.isNotEmpty) {
        cats.add(cat);
      }
    }
    _categories = cats.toList()..sort();
  }

  void _applyLocalFilters() {
    Iterable<Mineral> list = _allRecords;

    if (_selectedMaterialType != null) {
      list = list.where((m) => m.materialType == _selectedMaterialType);
    }

    if (_selectedCategory != null) {
      list = list.where((m) => m.category == _selectedCategory);
    }

    if (_verifiedOnly) {
      list = list.where(
        (m) => m.verificationStatus == VerificationStatus.verified,
      );
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _normalizeText(_searchQuery);
      list = list.where((m) {
        return _normalizeText(m.name).contains(q) ||
            (m.nameTr != null && _normalizeText(m.nameTr!).contains(q)) ||
            m.alternativeNames.any((a) => _normalizeText(a).contains(q)) ||
            (m.chemicalFormula != null &&
                _normalizeText(m.chemicalFormula!).contains(q)) ||
            (m.category != null && _normalizeText(m.category!).contains(q)) ||
            (m.descriptionTr != null &&
                _normalizeText(m.descriptionTr!).contains(q)) ||
            (m.description != null &&
                _normalizeText(m.description!).contains(q));
      });
    }

    final result = list.toList();
    result.sort((a, b) {
      final vCompare = a.verificationStatus.index.compareTo(
        b.verificationStatus.index,
      );
      if (vCompare != 0) return vCompare;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    _filteredRecords = result;
  }

  static String _normalizeText(String input) {
    return input.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().trim();
  }

  static const List<Mineral> _emergencyFallbackRecords = [
    Mineral(
      id: 1,
      name: 'Quartz',
      nameTr: 'Kuvars',
      materialType: MaterialType.mineral,
      category: 'Silikatlar',
      chemicalFormula: 'SiO2',
      descriptionTr:
          'Silisyum dioksit minerali. Mohs 7 sertlikte, camsı parlaklığa sahiptir.',
      hardnessMin: 7.0,
      hardnessMax: 7.0,
      luster: 'Vitreous',
      colors: ['şeffaf', 'beyaz', 'pembe', 'mor'],
      streak: 'beyaz',
      magneticBehavior: MagneticBehavior.nonMagnetic,
      mtaSlug: 'kuvars',
      sourceName: 'MTA',
      sourceUrl: 'https://www.mta.gov.tr/v3.0/bilgi-merkezi/kuvars',
      verificationStatus: VerificationStatus.partiallyVerified,
    ),
    Mineral(
      id: 2,
      name: 'Magnetite',
      nameTr: 'Magnetit',
      materialType: MaterialType.mineral,
      category: 'Oksitler',
      chemicalFormula: 'Fe3O4',
      descriptionTr: 'Güçlü manyetik özellik gösteren demir oksit minerali.',
      hardnessMin: 5.5,
      hardnessMax: 6.5,
      luster: 'Metallic',
      colors: ['siyah'],
      streak: 'siyah',
      magneticBehavior: MagneticBehavior.magnetic,
      mtaSlug: 'manyet',
      sourceName: 'MTA',
      sourceUrl: 'https://www.mta.gov.tr/v3.0/bilgi-merkezi/manyet',
      verificationStatus: VerificationStatus.partiallyVerified,
    ),
  ];
}
