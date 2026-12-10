/// Turkish-aware normalization and slug utilities that preserve original spelling
/// in primary display fields while indexing ASCII/Turkish-folded tokens for search.
class CatalogTextNormalizer {
  const CatalogTextNormalizer._();

  static String normalizeForSearch(String input) {
    final folded = input
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .replaceAll('Ş', 'ş')
        .replaceAll('Ğ', 'ğ')
        .replaceAll('Ü', 'ü')
        .replaceAll('Ö', 'ö')
        .replaceAll('Ç', 'ç')
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return folded;
  }

  /// Generates a stable lowercase ASCII slug from a material or class name.
  static String toSlug(String input) {
    final folded = normalizeForSearch(input);
    final slug = folded
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return slug;
  }
}
