import 'dart:convert';
import 'dart:io';

abstract class ProductCompanyDatasource {
  Map<String, List<String>> readProductToCompanies(String inputFilePath);

  void writeCompanyToProducts(String outputFilePath,
      Map<String, List<String>> companyToProducts);
}

class FileProductCompanyDatasource implements ProductCompanyDatasource {
  @override
  Map<String, List<String>> readProductToCompanies(String inputFilePath) {
    final file = File(inputFilePath);
    if (!file.existsSync()) {
      throw FileSystemException('Input file not found', inputFilePath);
    }
    final raw = file.readAsStringSync();
    final decoded = json.decode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Root must be a JSON object with product keys');
    }

    final normalized = <String, List<String>>{};
    decoded.forEach((productName, companiesDynamic) {
      if (companiesDynamic is! List) {
        throw FormatException('Value must be array for product: $productName');
      }
      final companyNames = <String>[];
      for (final company in companiesDynamic) {
        if (company is! String) {
          throw FormatException(
              'Company must be string for product: $productName');
        }
        final trimmed = company.trim();
        if (trimmed.isNotEmpty) {
          companyNames.add(trimmed);
        }
      }
      normalized[productName.trim()] = companyNames;
    });
    return normalized;
  }

  @override
  void writeCompanyToProducts(String outputFilePath,
      Map<String, List<String>> companyToProducts) {
    final sorted = Map<String, List<String>>.fromEntries(
      companyToProducts.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key)),
    );

    for (final entry in sorted.entries) {
      entry.value.sort((a, b) => a.compareTo(b));
    }

    final pretty = const JsonEncoder.withIndent('  ').convert(sorted);
    File(outputFilePath).writeAsStringSync('$pretty\n');
  }
}

class ProductCompanyRepository {
  Map<String, List<String>> invert(
      Map<String, List<String>> productToCompanies) {
    final companyToProductsSet = <String, Set<String>>{};

    productToCompanies.forEach((productName, companyList) {
      final normalizedProduct = productName.trim();
      if (normalizedProduct.isEmpty) return;

      for (final company in companyList) {
        final normalizedCompany = company.trim();
        if (normalizedCompany.isEmpty) continue;

        final productSet = companyToProductsSet.putIfAbsent(
            normalizedCompany, () => <String>{});
        productSet.add(normalizedProduct);
      }
    });

    final companyToProducts = <String, List<String>>{};
    companyToProductsSet.forEach((company, productSet) {
      companyToProducts[company] = productSet.toList();
    });
    return companyToProducts;
  }
}

class ProductCompanyController {
  final ProductCompanyDatasource datasource;
  final ProductCompanyRepository repository;

  ProductCompanyController({
    required this.datasource,
    required this.repository,
  });

  void invertFile({
    required String inputFilePath,
    required String outputFilePath,
  }) {
    final productToCompanies = datasource.readProductToCompanies(inputFilePath);
    if (productToCompanies.isEmpty) {
      datasource.writeCompanyToProducts(outputFilePath, const {});
      return;
    }
    final inverted = repository.invert(productToCompanies);
    datasource.writeCompanyToProducts(outputFilePath, inverted);
  }
}
