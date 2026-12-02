import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/mineral.dart';

/// Optional remote identification API client.
/// Never fabricates fallback mineral matches on network/server failure.
class ApiService {
  static const String baseUrl = 'http://10.0.2.2:8000/api';

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<IdentifyResult>> identify({
    required double hardnessMin,
    required double hardnessMax,
    String? luster,
    required MagneticBehavior magneticBehavior,
    required List<String> colors,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/identify/'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'hardness_min': hardnessMin,
              'hardness_max': hardnessMax,
              'luster': luster,
              'magnetic_behavior': magneticBehavior.jsonValue,
              'colors': colors,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> results =
            data is List ? data : (data['results'] as List<dynamic>? ?? []);
        return results
            .map((r) => IdentifyResult.fromJson(r as Map<String, dynamic>))
            .toList();
      }
      throw ApiException('Sunucu hatası: HTTP ${response.statusCode}');
    } on ApiException {
      rethrow;
    } on SocketException {
      throw ApiException('İnternet bağlantısı veya sunucu erişimi yok.');
    } on TimeoutException {
      throw ApiException('Sunucu zaman aşımına uğradı.');
    } on FormatException {
      throw ApiException('Sunucu yanıtı okunamadı.');
    }
  }
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}
