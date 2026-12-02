import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/mineral.dart';
import 'mta_service.dart';

enum RemoteErrorType {
  offline,
  timeout,
  serverError,
  invalidResponse,
}

class RemoteDataException implements Exception {
  final RemoteErrorType type;
  final String message;

  const RemoteDataException(this.type, this.message);

  @override
  String toString() => message;
}

/// Fetches mineral/rock updates from a remote JSON catalog or MTA source.
class RemoteMineralDataSource {
  final http.Client _client;
  final MtaService _mtaService;
  final String? _remoteCatalogUrl;

  RemoteMineralDataSource({
    http.Client? client,
    MtaService? mtaService,
    String? remoteCatalogUrl,
  })  : _client = client ?? http.Client(),
        _mtaService = mtaService ?? MtaService(client: client),
        _remoteCatalogUrl = remoteCatalogUrl;

  Future<List<Mineral>> fetchUpdates() async {
    final catalogUrl = _remoteCatalogUrl;
    if (catalogUrl != null && catalogUrl.trim().isNotEmpty) {
      return _fetchFromJsonCatalog(catalogUrl);
    }

    try {
      final catalog = await _mtaService.fetchCatalog();
      if (catalog.isEmpty) {
        throw const RemoteDataException(
          RemoteErrorType.offline,
          'Uzak veri kaynağına ulaşılamadı veya veri alınamadı.',
        );
      }
      return catalog;
    } on RemoteDataException {
      rethrow;
    } on SocketException {
      throw const RemoteDataException(
        RemoteErrorType.offline,
        'İnternet bağlantısı bulunamadı.',
      );
    } on TimeoutException {
      throw const RemoteDataException(
        RemoteErrorType.timeout,
        'Uzak veri kaynağı zaman aşımına uğradı.',
      );
    } catch (e) {
      throw RemoteDataException(
        RemoteErrorType.serverError,
        'Uzak veri kaynağıyla iletişim kurulamadı: $e',
      );
    }
  }

  Future<List<Mineral>> _fetchFromJsonCatalog(String url) async {
    try {
      final response = await _client
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 12));

      if (response.statusCode != 200) {
        throw RemoteDataException(
          RemoteErrorType.serverError,
          'Uzak sunucu hatası (HTTP ${response.statusCode}).',
        );
      }

      final Object? decoded = jsonDecode(response.body);
      final List<dynamic> items = decoded is List
          ? decoded
          : (decoded is Map<String, dynamic>
              ? (decoded['items'] as List<dynamic>? ??
                  decoded['results'] as List<dynamic>? ??
                  const [])
              : const []);

      return items.map(Mineral.tryFromJson).whereType<Mineral>().toList();
    } on RemoteDataException {
      rethrow;
    } on SocketException {
      throw const RemoteDataException(
        RemoteErrorType.offline,
        'İnternet bağlantısı yok. Çevrimdışı verilerle devam ediliyor.',
      );
    } on TimeoutException {
      throw const RemoteDataException(
        RemoteErrorType.timeout,
        'Sunucu yanıt vermedi (zaman aşımı).',
      );
    } on FormatException {
      throw const RemoteDataException(
        RemoteErrorType.invalidResponse,
        'Uzak sunucudan gelen veri okunamadı.',
      );
    }
  }
}
