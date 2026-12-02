import '../models/mineral.dart';
import 'local_mineral_data_source.dart';

/// Compatibility wrapper delegating to [LocalMineralDataSource].
class MineralDbService {
  final LocalMineralDataSource _localDataSource;

  MineralDbService({LocalMineralDataSource? localDataSource})
      : _localDataSource = localDataSource ?? LocalMineralDataSource();

  Future<List<Mineral>> loadAll() => _localDataSource.getAll();

  Future<List<Mineral>> search(String query) =>
      _localDataSource.getAll(query: query);

  Future<List<Mineral>> filterByCategory(String category) =>
      _localDataSource.getAll(category: category);

  Future<List<String>> getCategories() => _localDataSource.getCategories();
}
