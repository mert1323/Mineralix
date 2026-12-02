import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;
import '../models/mineral.dart';

class MtaService {
  static const String baseUrl = 'https://www.mta.gov.tr/v3.0';

  final http.Client _client;

  MtaService({http.Client? client}) : _client = client ?? http.Client();

  static const _featuredSlugs = [
    ('kuvars', 'Kuvars'),
    ('hematit', 'Hematit'),
    ('manyet', 'Magnetit'),
    ('kalsit', 'Kalsit'),
    ('pirit', 'Pirit'),
    ('talk', 'Talk'),
    ('fluorit', 'Florit'),
    ('grafit', 'Grafit'),
  ];

  Future<List<Mineral>> fetchCatalog() async {
    final slugs = await _fetchIndustrialSlugs();
    final featured = await Future.wait(
      _featuredSlugs.map((e) => fetchMineral(e.$1, displayName: e.$2)),
    );

    final featuredSlugs = _featuredSlugs.map((e) => e.$1).toSet();
    final extraSlugs = slugs.where((s) => !featuredSlugs.contains(s)).toList();

    final extras = extraSlugs.map((slug) => _stubMineral(slug)).toList();

    return [
      ...featured.whereType<Mineral>(),
      ...extras,
    ];
  }

  Future<Mineral?> fetchMineral(String slug, {String? displayName}) async {
    try {
      final response = await _client
          .get(
            Uri.parse('$baseUrl/bilgi-merkezi/$slug'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return null;

      final body = _decodeBody(response);
      final document = html_parser.parse(body);

      final title = document.querySelector('h1')?.text.trim() ??
          displayName ??
          _titleFromSlug(slug);
      final paragraphs = document
          .querySelectorAll('p')
          .map((e) => _cleanText(e.text))
          .where((t) => t.length > 40)
          .toList();

      final description = paragraphs.isNotEmpty
          ? paragraphs.take(3).join('\n\n')
          : '$title hakkında MTA bilgi merkezi verisi.';

      final imagePath = _extractImagePath(body);
      final imageUrl = imagePath != null ? '$baseUrl/$imagePath' : null;
      final fullText = paragraphs.join(' ');

      final (hMin, hMax) = _parseHardnessRange(fullText);

      return Mineral(
        id: slug.hashCode.abs(),
        name: _normalizeTitle(title),
        nameTr: _normalizeTitle(title),
        descriptionTr: description,
        hardnessMin: hMin,
        hardnessMax: hMax,
        luster: _parseLuster(fullText),
        colors: _parseColors(fullText),
        magneticBehavior: _parseMagnetic(fullText, slug),
        imageUrl: imageUrl,
        imageSource: imageUrl != null ? 'MTA Bilgi Merkezi' : null,
        mtaSlug: slug,
        sourceName: 'MTA Bilgi Merkezi',
        sourceUrl: '$baseUrl/bilgi-merkezi/$slug',
        verificationStatus: VerificationStatus.partiallyVerified,
      );
    } catch (_) {
      return _stubMineral(slug, displayName: displayName);
    }
  }

  Future<List<String>> _fetchIndustrialSlugs() async {
    try {
      final response = await _client
          .get(
            Uri.parse('$baseUrl/bilgi-merkezi/endustriyel-hammaddeler'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return [];

      final body = _decodeBody(response);
      final regex = RegExp(r'bilgi-merkezi/([a-z0-9\-]+)');
      final matches = regex.allMatches(body).map((m) => m.group(1)!).toSet();

      return matches.where((s) => !_ignoredSlugs.contains(s)).toList()..sort();
    } catch (_) {
      return [];
    }
  }

  Mineral _stubMineral(String slug, {String? displayName}) {
    final resolvedName = displayName ?? _titleFromSlug(slug);
    return Mineral(
      id: slug.hashCode.abs(),
      name: resolvedName,
      nameTr: resolvedName,
      descriptionTr:
          '$resolvedName — MTA bilgi merkezi kaydı (ayrıntılı özellikler çevrimiçi doğrulama bekliyor).',
      mtaSlug: slug,
      sourceName: 'MTA Bilgi Merkezi',
      sourceUrl: '$baseUrl/bilgi-merkezi/$slug',
      verificationStatus: VerificationStatus.unverified,
    );
  }

  static const _ignoredSlugs = {
    'endustriyel-hammaddeler',
    'mineraller',
    'maden-kullanim-alanlari',
    'ekonomik-gostergeler',
    'heyelan',
    'il-maden-potansiyelleri',
    'kiymetli-taslar',
    'maden-arama-asamalari',
    'maden-dis-ticaret',
    'maden-dis-ticaret-aylik-veriler',
    'maden-serisi',
    'maden-yataklari',
    'nukleer-enerji-hammaddeler',
    'planlamada-yerbilim-verileri',
    'son-depremler',
    'turkiyenin-deprem-potansiyeli',
  };

  String? _extractImagePath(String html) {
    final regex = RegExp(
      r'''(?:src|href)=["'](sayfalar/bilgi-merkezi/[^"']+\.(?:jpg|jpeg|png))["']''',
      caseSensitive: false,
    );
    final match = regex.firstMatch(html);
    return match?.group(1);
  }

  (double?, double?) _parseHardnessRange(String text) {
    final rangeRegex = RegExp(
      r'(?:Mohs|sertli[gğ]i)[^0-9]{0,20}(\d+(?:[.,]\d+)?)\s*[-–]\s*(\d+(?:[.,]\d+)?)',
      caseSensitive: false,
    ).firstMatch(text);
    if (rangeRegex != null) {
      final minVal = double.tryParse(rangeRegex.group(1)!.replaceAll(',', '.'));
      final maxVal = double.tryParse(rangeRegex.group(2)!.replaceAll(',', '.'));
      if (minVal != null && maxVal != null && minVal >= 0 && maxVal <= 10) {
        return minVal <= maxVal ? (minVal, maxVal) : (maxVal, minVal);
      }
    }

    final single = RegExp(
      r'(?:Mohs|sertli[gğ]i)[^0-9]{0,20}(\d+(?:[.,]\d+)?)',
      caseSensitive: false,
    ).firstMatch(text);
    if (single != null) {
      final val = double.tryParse(single.group(1)!.replaceAll(',', '.'));
      if (val != null && val >= 0 && val <= 10) {
        return (val, val);
      }
    }

    return (null, null);
  }

  String? _parseLuster(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('metalik')) return 'Metallic';
    if (lower.contains('camsı') || lower.contains('cam parlak')) {
      return 'Vitreous';
    }
    if (lower.contains('inci')) return 'Pearly';
    if (lower.contains('ipek')) return 'Silky';
    if (lower.contains('reçine')) return 'Resinous';
    if (lower.contains('yağlı')) return 'Greasy';
    if (lower.contains('mat') || lower.contains('topraksı')) {
      return 'Dull/Earthy';
    }
    return null;
  }

  List<String> _parseColors(String text) {
    const colorWords = [
      'beyaz',
      'siyah',
      'gri',
      'kırmızı',
      'turuncu',
      'sarı',
      'yeşil',
      'mavi',
      'mor',
      'pembe',
      'kahverengi',
      'şeffaf',
    ];
    final lower = text.toLowerCase();
    return colorWords.where((c) => lower.contains(c)).toList();
  }

  MagneticBehavior _parseMagnetic(String text, String slug) {
    final lower = text.toLowerCase();
    if (lower.contains('manyetik değil') ||
        lower.contains('manyetik değildir')) {
      return MagneticBehavior.nonMagnetic;
    }
    if (lower.contains('zayıf manyetik')) {
      return MagneticBehavior.weaklyMagnetic;
    }
    if (lower.contains('manyetik') || slug == 'manyet') {
      return MagneticBehavior.magnetic;
    }
    return MagneticBehavior.unknown;
  }

  String _titleFromSlug(String slug) {
    if (slug == 'manyet') return 'Magnetit';
    if (slug == 'fluorit') return 'Florit';
    return slug[0].toUpperCase() + slug.substring(1);
  }

  String _normalizeTitle(String title) {
    if (title.toUpperCase() == 'MANYET') return 'Magnetit';
    if (title.toUpperCase() == 'FLUORİT' || title.toUpperCase() == 'FLUORIT') {
      return 'Florit';
    }
    return title.isNotEmpty
        ? '${title[0].toUpperCase()}${title.substring(1).toLowerCase()}'
        : title;
  }

  String _cleanText(String text) {
    return text
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  String _decodeBody(http.Response response) {
    final charset = RegExp(
      r'charset=([^";\s]+)',
      caseSensitive: false,
    ).firstMatch(response.headers['content-type'] ?? '')?.group(1);

    if (charset != null && charset.toLowerCase().contains('utf')) {
      return utf8.decode(response.bodyBytes, allowMalformed: true);
    }
    return latin1.decode(response.bodyBytes, allowInvalid: true);
  }

  Map<String, String> get _headers => const {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        'Accept': 'text/html,application/xhtml+xml',
        'Accept-Language': 'tr-TR,tr;q=0.9',
      };
}
