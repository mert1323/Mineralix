/// Lightweight RFC-4180-compatible CSV parser for structured catalog imports.
class CsvTableParser {
  const CsvTableParser._();

  static List<Map<String, String>> parseToMaps(String csvContent) {
    final rows = _parseRows(csvContent);
    if (rows.isEmpty) return const [];

    final headers = rows.first.map((h) => h.trim()).toList();
    if (headers.every((h) => h.isEmpty)) return const [];

    final result = <Map<String, String>>[];
    for (int r = 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.every((c) => c.trim().isEmpty)) continue;

      final map = <String, String>{};
      for (int c = 0; c < headers.length; c++) {
        final key = headers[c];
        if (key.isEmpty) continue;
        map[key] = c < row.length ? row[c].trim() : '';
      }
      result.add(map);
    }
    return result;
  }

  static List<List<String>> _parseRows(String input) {
    final rows = <List<String>>[];
    var currentRow = <String>[];
    final field = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < input.length && input[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          currentRow.add(field.toString());
          field.clear();
        } else if (ch == '\r') {
          if (i + 1 < input.length && input[i + 1] == '\n') {
            i++;
          }
          currentRow.add(field.toString());
          field.clear();
          rows.add(currentRow);
          currentRow = <String>[];
        } else if (ch == '\n') {
          currentRow.add(field.toString());
          field.clear();
          rows.add(currentRow);
          currentRow = <String>[];
        } else {
          field.write(ch);
        }
      }
    }

    if (field.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(field.toString());
      rows.add(currentRow);
    }

    return rows;
  }
}
