import 'dart:collection';
import 'dart:convert';
import 'dart:io';


Map<String, Set<String>> readCompanies(String filePath) {
  final file = File(filePath);
  if (!file.existsSync()) {
    throw FileSystemException('File not found', filePath);
  }
  final decoded = json.decode(file.readAsStringSync());
  if (decoded is! Map<String, dynamic>) {
    throw FormatException('Expected JSON object { "Company": [products] }');
  }

  final result = <String, Set<String>>{};
  decoded.forEach((key, value) {
    if (value is! List) {
      throw FormatException('Products for "$key" must be List<String>');
    }

    final unique = LinkedHashSet<String>();
    for (final item in value) {
      if (item is! String) {
        throw FormatException('Product must be String for "$key"');
      }
      final trimmed = item.trim();
      if (trimmed.isNotEmpty) unique.add(trimmed);
    }

    final company = key.trim();
    if (company.isEmpty) return;
    result[company] = Set<String>.unmodifiable(unique);
  });

  return result;
}

List<String> readBasket(String filePath) {
  final file = File(filePath);
  if (!file.existsSync()) {
    throw FileSystemException('File not found', filePath);
  }
  final decoded = json.decode(file.readAsStringSync());

  List raw;
  if (decoded is List) {
    raw = decoded;
  } else if (decoded is Map<String, dynamic> && decoded['items'] is List) {
    raw = decoded['items'] as List;
  } else {
    throw FormatException('Expected JSON array ["p1", ...] or {"items":[...]}');
  }

  final unique = Set<String>();
  for (final item in raw) {
    if (item is! String) {
      throw FormatException('Basket item must be String');
    }
    final trimmed = item.trim();
    if (trimmed.isNotEmpty) unique.add(trimmed);
  }
  return unique.toList();
}
